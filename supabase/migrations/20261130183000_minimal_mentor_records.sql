-- SheBelongs: keep mentor records minimal and coded.
-- Rules (from the Sisters Program Tracker):
--  - Every record gets a code (M-001 ...). Lists show codes, not names.
--  - No references, no photos, and no ID or background check details in the database.
--    Those stay in the secure drive.

-- 1. Codes
create sequence if not exists public.mentor_code_seq;

alter table public.mentor_applications add column if not exists applicant_code text unique;

create or replace function public.set_mentor_code()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.applicant_code is null then
    new.applicant_code := 'M-' || lpad(nextval('public.mentor_code_seq')::text, 3, '0');
  end if;
  return new;
end;
$$;

drop trigger if exists mentor_code_before_insert on public.mentor_applications;
create trigger mentor_code_before_insert
  before insert on public.mentor_applications
  for each row execute function public.set_mentor_code();

-- Existing rows (if any) get codes too.
update public.mentor_applications
set applicant_code = 'M-' || lpad(nextval('public.mentor_code_seq')::text, 3, '0')
where applicant_code is null;

-- 2. Remove references and photo pointers from the database
alter table public.mentor_applications drop column if exists reference_name;
alter table public.mentor_applications drop column if exists reference_contact;
alter table public.mentor_applications drop column if exists paper_image_path;

-- 3. No photo storage: remove the paper-photo policies
drop policy if exists "admins upload paper forms" on storage.objects;
drop policy if exists "admins read paper forms" on storage.objects;
