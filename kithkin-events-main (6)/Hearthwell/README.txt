Hearthwell event registration system (PHP + SQL Server)

Start: double-click start-site.bat or run php -S localhost:8000 from this folder.
Requires PHP with pdo_sqlsrv and the kithkin SQL Server database.

Database: for a new install, run ../kithkin-database/database.sql in SSMS.
For an existing database, back it up and run ../kithkin-database/remove_guest_email_migration.sql.

Guest registration uses name + optional phone. Guest email is not collected. Organizer login still uses email. Ticket codes are used to find bookings and download PDF passes.
