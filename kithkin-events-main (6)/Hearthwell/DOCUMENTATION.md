# Hearthwell Database Documentation (Updated)

## Registration data
- Guest registration requires a full name. Phone number is optional.
- Guest email is no longer collected or used by the application. The legacy `registrations.email` column is retained as nullable for historical data only.
- Organizer accounts still use `users.email` for login.
- Ticket codes are unique (HW- plus 16 hexadecimal characters) and are used to retrieve, download, print, or cancel a booking.
- Duplicate registration matching uses the same event, guest name, and phone number. A blank phone is treated consistently as blank; therefore two guests with the same name and no phone in one event will be treated as a duplicate.

## Main relationships
- `categories` one-to-many `events`.
- `events` one-to-many `registrations`.
- `users` one-to-many `events` through optional `organizer_id` in the current schema.
- `audit_log` records event and registration changes.

## Stored procedures used by the application
- `sp_register(@event_id,@name,@phone,@code)` handles seat locking, duplicate detection, full events, and reactivation.
- `sp_booking_find(@code)` retrieves an active booking by ticket code.
- `sp_reg_by_code(@code,@event_id)` retrieves a registration for its event page.
- `sp_guests(@event_id,@search)` searches guest name, phone, or ticket code.
- `sp_user_get` and `sp_user_create` continue to use organizer email.

## Apply the update
For an existing database, run `remove_guest_email_migration.sql` in SSMS after backing up the database. For a fresh installation, run `database.sql` instead. Do not run the clean-install script over a database containing data because it drops and recreates application objects.
