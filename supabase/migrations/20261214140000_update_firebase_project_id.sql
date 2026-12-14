-- Switch authorized Firebase JWT issuer/audience to new project visitor-management-app-2b848
create or replace function public.is_authorized_visitor_photo_actor()
returns boolean
language sql
stable
set search_path = ''
as $$
  select
    coalesce((select auth.jwt() ->> 'role'), '') = 'authenticated'
    or (
      coalesce((select auth.jwt() ->> 'iss'), '') = 'https://securetoken.google.com/visitor-management-app-2b848'
      and coalesce((select auth.jwt() ->> 'aud'), '') = 'visitor-management-app-2b848'
      and coalesce((select auth.jwt() ->> 'sub'), '') <> ''
    );
$$;
