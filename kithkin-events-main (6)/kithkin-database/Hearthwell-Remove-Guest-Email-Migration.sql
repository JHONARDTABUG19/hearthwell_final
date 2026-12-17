/*
  HEARTHWELL UPDATE: remove guest email from registration workflows.
  Keeps dbo.users.email for organizer login and preserves old registrations.email values.
  Phone remains OPTIONAL. Duplicate matching uses event + name + phone (NULL/blank treated alike).
  Run this against the existing kithkin database in SSMS. Back up first.
*/
USE kithkin;
GO

-- Remove guest-email-only constraints, retaining the column for historical records.
IF EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id=OBJECT_ID('dbo.registrations') AND name='ck_reg_email')
    ALTER TABLE dbo.registrations DROP CONSTRAINT ck_reg_email;
IF EXISTS (SELECT 1 FROM sys.key_constraints WHERE parent_object_id=OBJECT_ID('dbo.registrations') AND name='uq_reg_event_email')
    ALTER TABLE dbo.registrations DROP CONSTRAINT uq_reg_event_email;
ALTER TABLE dbo.registrations ALTER COLUMN email NVARCHAR(255) NULL;
GO

CREATE OR ALTER VIEW dbo.vw_guests AS
SELECT r.id,r.event_id,e.title,r.name,r.phone,r.code,r.created
FROM dbo.registrations r
JOIN dbo.events e ON e.id=r.event_id
WHERE r.cancelled=0;
GO

CREATE OR ALTER TRIGGER dbo.trg_registrations_audit ON dbo.registrations AFTER INSERT,UPDATE,DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.audit_log(table_name,record_id,action,details)
    SELECT 'registrations',COALESCE(i.id,d.id),
      CASE WHEN d.id IS NULL THEN 'REGISTER' WHEN i.id IS NULL THEN 'DELETE'
           WHEN i.cancelled=1 AND d.cancelled=0 THEN 'CANCEL'
           WHEN i.cancelled=0 AND d.cancelled=1 THEN 'REACTIVATE' ELSE 'UPDATE' END,
      COALESCE(i.name,d.name)
    FROM inserted i FULL OUTER JOIN deleted d ON i.id=d.id;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_register
    @event_id INT,
    @name NVARCHAR(100),
    @phone NVARCHAR(40),
    @code NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRAN;
    DECLARE @cap INT,@taken INT,@rid INT,@cancelled BIT,@existing NVARCHAR(20);

    SELECT @cap=capacity
    FROM dbo.events WITH (UPDLOCK,HOLDLOCK)
    WHERE id=@event_id AND status='published';
    IF @cap IS NULL
    BEGIN
        ROLLBACK;
        SELECT 'NOT_FOUND' AS status,CAST(NULL AS NVARCHAR(20)) AS code;
        RETURN;
    END;

    SELECT TOP (1) @rid=id,@cancelled=cancelled,@existing=code
    FROM dbo.registrations
    WHERE event_id=@event_id AND name=@name
      AND ISNULL(phone,'')=ISNULL(NULLIF(@phone,''),'')
    ORDER BY CASE WHEN cancelled=0 THEN 0 ELSE 1 END,id DESC;

    IF @rid IS NOT NULL AND @cancelled=0
    BEGIN
        COMMIT;
        SELECT 'DUPLICATE' AS status,@existing AS code;
        RETURN;
    END;

    SELECT @taken=COUNT(*) FROM dbo.registrations WHERE event_id=@event_id AND cancelled=0;
    IF @taken>=@cap
    BEGIN
        COMMIT;
        SELECT 'FULL' AS status,CAST(NULL AS NVARCHAR(20)) AS code;
        RETURN;
    END;

    IF @rid IS NULL
        INSERT dbo.registrations(event_id,name,phone,code)
        VALUES(@event_id,@name,NULLIF(@phone,''),@code);
    ELSE
        UPDATE dbo.registrations
        SET cancelled=0,code=@code,name=@name,phone=NULLIF(@phone,''),created=SYSDATETIME()
        WHERE id=@rid;

    COMMIT;
    SELECT 'OK' AS status,@code AS code;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_booking_find @code NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.vw_guests WHERE code=@code;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_guests
    @event_id INT=0,
    @search NVARCHAR(100)=''
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.vw_guests
    WHERE (@event_id=0 OR event_id=@event_id)
      AND (@search='' OR name LIKE '%'+@search+'%'
           OR ISNULL(phone,'') LIKE '%'+@search+'%'
           OR code LIKE '%'+@search+'%')
    ORDER BY created DESC;
END;
GO
