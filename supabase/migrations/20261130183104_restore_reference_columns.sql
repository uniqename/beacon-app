-- Restore reference columns the website form already collects (owner decision pending on tracker rule).
alter table public.mentor_applications add column if not exists reference_name text;
alter table public.mentor_applications add column if not exists reference_contact text;
