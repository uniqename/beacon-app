-- Tracker rule: references stay in the secure drive, not in the app or database.
alter table public.mentor_applications drop column if exists reference_name;
alter table public.mentor_applications drop column if exists reference_contact;
