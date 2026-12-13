-- Private storage bucket for PosGate visitor evidence photos only
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'visit-evidence',
  'visit-evidence',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create or replace function public.is_authorized_visitor_photo_actor()
returns boolean
language sql
stable
set search_path = ''
as $$
  select
    coalesce((select auth.jwt() ->> 'role'), '') = 'authenticated'
    or (
      coalesce((select auth.jwt() ->> 'iss'), '') = 'https://securetoken.google.com/supplier-visitor-app'
      and coalesce((select auth.jwt() ->> 'aud'), '') = 'supplier-visitor-app'
      and coalesce((select auth.jwt() ->> 'sub'), '') <> ''
    );
$$;

drop policy if exists "posgate_read_visit_evidence" on storage.objects;
create policy "posgate_read_visit_evidence"
  on storage.objects for select
  to authenticated, anon
  using (
    bucket_id = 'visit-evidence'
    and (select public.is_authorized_visitor_photo_actor())
  );

drop policy if exists "posgate_insert_visit_evidence" on storage.objects;
create policy "posgate_insert_visit_evidence"
  on storage.objects for insert
  to authenticated, anon
  with check (
    bucket_id = 'visit-evidence'
    and (select public.is_authorized_visitor_photo_actor())
  );

drop policy if exists "posgate_update_visit_evidence" on storage.objects;
create policy "posgate_update_visit_evidence"
  on storage.objects for update
  to authenticated, anon
  using (
    bucket_id = 'visit-evidence'
    and (select public.is_authorized_visitor_photo_actor())
  )
  with check (
    bucket_id = 'visit-evidence'
    and (select public.is_authorized_visitor_photo_actor())
  );

drop policy if exists "posgate_delete_visit_evidence" on storage.objects;
create policy "posgate_delete_visit_evidence"
  on storage.objects for delete
  to authenticated, anon
  using (
    bucket_id = 'visit-evidence'
    and (select public.is_authorized_visitor_photo_actor())
  );
