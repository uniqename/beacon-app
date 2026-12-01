-- Secure drive: private storage for paper originals, consent forms and reference letters.
-- Only signed-in admins (public.is_mentor_admin) can see or change files.
-- Files are stored under the applicant code (M-001/...), never under a name.
insert into storage.buckets (id, name, public)
values ('secure-drive', 'secure-drive', false)
on conflict (id) do nothing;

create policy "admins read secure drive"
  on storage.objects for select to authenticated
  using (bucket_id = 'secure-drive' and public.is_mentor_admin());

create policy "admins add to secure drive"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'secure-drive' and public.is_mentor_admin());

create policy "admins update secure drive"
  on storage.objects for update to authenticated
  using (bucket_id = 'secure-drive' and public.is_mentor_admin())
  with check (bucket_id = 'secure-drive' and public.is_mentor_admin());

create policy "admins delete from secure drive"
  on storage.objects for delete to authenticated
  using (bucket_id = 'secure-drive' and public.is_mentor_admin());
