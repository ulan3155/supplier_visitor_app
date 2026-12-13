-- =============================================================================
-- PosGate Visitor Management System - Supabase Postgres + Private Storage Schema
-- Compatible with Firebase Third-Party Auth in Supabase
-- =============================================================================

-- 1. Master Kartu VISITOR (anti-duplikat + QR payload)
create table if not exists public.kartu_visitor (
  id text primary key,
  card_number text not null unique,
  qr_code text not null unique,
  status text not null default 'tersedia'
    check (status in ('tersedia', 'dipinjam', 'nonaktif')),
  active_visit_id uuid null,
  updated_at timestamptz not null default now()
);

-- Seed default VIS-01 s/d VIS-20
insert into public.kartu_visitor (id, card_number, qr_code, status)
select
  'VIS-' || lpad(i::text, 2, '0'),
  'VIS-' || lpad(i::text, 2, '0'),
  'VISITOR_CARD:VIS-' || lpad(i::text, 2, '0'),
  'tersedia'
from generate_series(1, 20) as i
on conflict (id) do nothing;

-- 2. Master Data Visitor (Identitas KTP/SIM/Paspor/Lainnya + Kendaraan + Foto)
create table if not exists public.visitors (
  id uuid primary key default gen_random_uuid(),
  full_name text not null check (char_length(full_name) between 1 and 120),
  id_type text not null default 'ktp'
    check (id_type in ('ktp', 'sim', 'paspor', 'kitas', 'idCard', 'kartuPelajar', 'lainnya')),
  id_type_other text not null default '',
  nik text not null unique check (char_length(nik) between 6 and 32),
  company_name text not null check (char_length(company_name) between 1 and 150),
  active_phone text not null check (char_length(active_phone) between 6 and 30),
  address text not null default '',
  status text not null default 'aktif'
    check (status in ('aktif', 'blacklist', 'nonaktif')),
  is_verified boolean not null default false,
  vehicle_type text not null default '',
  vehicle_brand_model text not null default '',
  vehicle_plate text not null default '',
  known_plates text[] not null default '{}',
  ktp_long_term_photo_path text null,
  face_long_term_photo_path text null,
  plate_short_term_photo_path text null,
  vehicle_short_term_photo_path text null,
  short_term_updated_at timestamptz null,
  visit_count integer not null default 0,
  last_visit_at timestamptz null,
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  created_by_uid text not null,
  updated_by_uid text not null
);

-- 3. Tabel Kunjungan Buku Tamu Digital (Reguler / Instansi / Darurat)
create table if not exists public.kunjungan (
  id uuid primary key default gen_random_uuid(),
  visit_category text not null default 'reguler'
    check (visit_category in ('reguler', 'instansi', 'darurat')),
  emergency_category text not null default '',
  visitor_name text not null check (char_length(visitor_name) between 1 and 120),
  company_name text not null default '',
  position_title text not null default '',
  phone_number text not null default '' check (char_length(phone_number) <= 30),
  person_count integer not null default 1 check (person_count between 1 and 500),
  vehicle_type text not null default '',
  vehicle_plate text not null default '',
  host_target text not null check (char_length(host_target) between 1 and 150),
  visit_purpose text not null check (char_length(visit_purpose) between 1 and 200),
  escort_name text not null default '',
  participant_list text not null default '',
  guaranteed_id_type text not null default 'ktp'
    check (guaranteed_id_type in ('ktp', 'sim', 'paspor', 'kitas', 'idCard', 'kartuPelajar', 'lainnya')),
  guaranteed_id_type_other text not null default '',
  id_verified_visually boolean not null default false,
  privacy_consent boolean not null default false,
  is_collective_card boolean not null default false,
  bypass_card boolean not null default false,
  visitor_card_id text null references public.kartu_visitor(id),
  visitor_card_number text not null default '',
  visitor_card_ids text[] not null default '{}',
  visitor_card_numbers text[] not null default '{}',
  face_photo_path text null,
  assignment_letter_photo_path text null,
  check_in_at timestamptz not null default now(),
  check_out_at timestamptz null,
  status text not null default 'dipinjam' check (status in ('dipinjam', 'selesai')),
  check_in_officer_id text not null,
  check_in_officer_name text not null,
  check_out_officer_id text null,
  check_out_officer_name text null,
  card_returned boolean not null default false,
  check_out_notes text not null default '',
  notes text not null default '',
  updated_at timestamptz not null default now()
);

create index if not exists idx_kunjungan_status_checkin
  on public.kunjungan (status, check_in_at desc);

create index if not exists idx_kunjungan_checkin_desc
  on public.kunjungan (check_in_at desc);

-- 4. Atomic RPC helpers for Check-in & Check-out
create or replace function public.checkin_visitor_visit(
  p_visit_category text default 'reguler',
  p_emergency_category text default '',
  p_visitor_name text default '',
  p_company_name text default '',
  p_position_title text default '',
  p_phone_number text default '',
  p_person_count integer default 1,
  p_vehicle_type text default '',
  p_vehicle_plate text default '',
  p_host_target text default '',
  p_visit_purpose text default '',
  p_escort_name text default '',
  p_participant_list text default '',
  p_guaranteed_id_type text default 'ktp',
  p_guaranteed_id_type_other text default '',
  p_id_verified_visually boolean default false,
  p_privacy_consent boolean default false,
  p_is_collective_card boolean default false,
  p_bypass_card boolean default false,
  p_visitor_card_ids text[] default '{}',
  p_face_photo_path text default null,
  p_assignment_letter_photo_path text default null,
  p_check_in_officer_id text default '',
  p_check_in_officer_name text default '',
  p_notes text default ''
)
returns public.kunjungan
language plpgsql
security invoker
as $$
declare
  v_card public.kartu_visitor;
  v_visit public.kunjungan;
  v_ids text[] := coalesce(p_visitor_card_ids, '{}');
  v_nums text[] := '{}';
  v_cid text;
  v_primary_id text := null;
  v_primary_num text := '';
begin
  if array_length(v_ids, 1) is null and p_visit_category = 'reguler' then
    raise exception 'Kartu VISITOR wajib dipilih untuk kunjungan reguler';
  end if;

  if array_length(v_ids, 1) is not null then
    foreach v_cid in array v_ids loop
      select * into v_card
      from public.kartu_visitor
      where id = v_cid
      for update;

      if not found then
        raise exception 'Kartu VISITOR % tidak ditemukan', v_cid;
      end if;

      if v_card.status <> 'tersedia' then
        raise exception 'Kartu VISITOR % sedang tidak tersedia (status: %)', v_card.card_number, v_card.status;
      end if;

      v_nums := array_append(v_nums, v_card.card_number);
    end loop;
    v_primary_id := v_ids[1];
    v_primary_num := v_nums[1];
  end if;

  insert into public.kunjungan (
    visit_category, emergency_category, visitor_name, company_name, position_title,
    phone_number, person_count, vehicle_type, vehicle_plate, host_target,
    visit_purpose, escort_name, participant_list,
    guaranteed_id_type, guaranteed_id_type_other, id_verified_visually,
    privacy_consent, is_collective_card, bypass_card,
    visitor_card_id, visitor_card_number, visitor_card_ids, visitor_card_numbers,
    face_photo_path, assignment_letter_photo_path,
    status, check_in_officer_id, check_in_officer_name, notes
  ) values (
    coalesce(p_visit_category, 'reguler'), coalesce(p_emergency_category, ''),
    p_visitor_name, coalesce(p_company_name, ''), coalesce(p_position_title, ''),
    coalesce(p_phone_number, ''), greatest(1, coalesce(p_person_count, 1)),
    coalesce(p_vehicle_type, ''), coalesce(p_vehicle_plate, ''), p_host_target,
    p_visit_purpose, coalesce(p_escort_name, ''), coalesce(p_participant_list, ''),
    coalesce(p_guaranteed_id_type, 'ktp'), coalesce(p_guaranteed_id_type_other, ''),
    coalesce(p_id_verified_visually, false), coalesce(p_privacy_consent, false),
    coalesce(p_is_collective_card, false), coalesce(p_bypass_card, false),
    v_primary_id, v_primary_num, v_ids, v_nums,
    p_face_photo_path, p_assignment_letter_photo_path,
    'dipinjam', p_check_in_officer_id, p_check_in_officer_name, coalesce(p_notes, '')
  ) returning * into v_visit;

  if array_length(v_ids, 1) is not null then
    update public.kartu_visitor
    set status = 'dipinjam',
        active_visit_id = v_visit.id,
        updated_at = now()
    where id = any(v_ids);
  end if;

  return v_visit;
end;
$$;

create or replace function public.checkout_visitor_visit(
  p_visit_id uuid,
  p_check_out_officer_id text,
  p_check_out_officer_name text,
  p_check_out_notes text default ''
)
returns public.kunjungan
language plpgsql
security invoker
as $$
declare
  v_visit public.kunjungan;
begin
  select * into v_visit
  from public.kunjungan
  where id = p_visit_id
  for update;

  if not found then
    raise exception 'Data kunjungan tidak ditemukan';
  end if;

  if v_visit.status <> 'dipinjam' then
    raise exception 'Kunjungan ini sudah berstatus selesai';
  end if;

  update public.kunjungan
  set status = 'selesai',
      check_out_at = now(),
      check_out_officer_id = p_check_out_officer_id,
      check_out_officer_name = p_check_out_officer_name,
      card_returned = (v_visit.visitor_card_id is not null or array_length(v_visit.visitor_card_ids, 1) is not null),
      check_out_notes = coalesce(p_check_out_notes, ''),
      updated_at = now()
  where id = p_visit_id
  returning * into v_visit;

  if array_length(v_visit.visitor_card_ids, 1) is not null then
    update public.kartu_visitor
    set status = 'tersedia',
        active_visit_id = null,
        updated_at = now()
    where id = any(v_visit.visitor_card_ids);
  elsif v_visit.visitor_card_id is not null then
    update public.kartu_visitor
    set status = 'tersedia',
        active_visit_id = null,
        updated_at = now()
    where id = v_visit.visitor_card_id;
  end if;

  return v_visit;
end;
$$;

-- 5. Row Level Security (Firebase Third-Party Auth JWT: role = authenticated)
alter table public.kartu_visitor enable row level security;
alter table public.visitors enable row level security;
alter table public.kunjungan enable row level security;

create policy "authenticated_read_cards"
  on public.kartu_visitor for select to authenticated using (true);

create policy "authenticated_write_cards"
  on public.kartu_visitor for all to authenticated using (true) with check (true);

create policy "authenticated_read_visitors"
  on public.visitors for select to authenticated using (true);

create policy "authenticated_write_visitors"
  on public.visitors for all to authenticated using (true) with check (true);

create policy "authenticated_read_visits"
  on public.kunjungan for select to authenticated using (true);

create policy "authenticated_write_visits"
  on public.kunjungan for all to authenticated using (true) with check (true);

-- 6. Private Storage Bucket for Internal Photos (Live Selfie, Surat Tugas, Plat)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'visit-evidence',
  'visit-evidence',
  false,
  2097152,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "authenticated_upload_visit_evidence"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'visit-evidence');

create policy "authenticated_read_visit_evidence"
  on storage.objects for select to authenticated
  using (bucket_id = 'visit-evidence');

create policy "authenticated_delete_visit_evidence"
  on storage.objects for delete to authenticated
  using (bucket_id = 'visit-evidence');
