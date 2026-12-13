-- =============================================================================
-- Supplier Visitor App (PosGate) - Supabase Postgres + Private Storage Schema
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

-- 2. Tabel Kunjungan Penerimaan Barang Supplier (sesuai ASI + field pos security)
create table if not exists public.kunjungan (
  id uuid primary key default gen_random_uuid(),
  supplier_name text not null check (char_length(supplier_name) between 1 and 120),
  company_name text not null check (char_length(company_name) between 1 and 150),
  phone_number text not null check (char_length(phone_number) between 6 and 30),
  item_name text not null check (char_length(item_name) between 1 and 200),
  ktp_guaranteed boolean not null default true,
  visitor_card_id text not null references public.kartu_visitor(id),
  visitor_card_number text not null,
  check_in_at timestamptz not null default now(),
  check_out_at timestamptz null,
  status text not null default 'dipinjam' check (status in ('dipinjam', 'selesai')),
  check_in_officer_id text not null,
  check_in_officer_name text not null,
  check_out_officer_id text null,
  check_out_officer_name text null,
  vehicle_plate text not null default '',
  delivery_order_number text not null default '',
  item_quantity numeric null check (item_quantity is null or item_quantity >= 0),
  item_unit text not null default '',
  notes text not null default '',
  ktp_photo_path text null,
  item_photo_path text null,
  delivery_order_photo_path text null,
  vehicle_photo_path text null,
  ktp_returned boolean not null default false,
  card_returned boolean not null default false,
  updated_at timestamptz not null default now()
);

-- Prevent duplicate active visit on the same VISITOR card
create unique index if not exists idx_kunjungan_active_card
  on public.kunjungan (visitor_card_id)
  where status = 'dipinjam';

create index if not exists idx_kunjungan_status_checkin
  on public.kunjungan (status, check_in_at desc);

create index if not exists idx_kunjungan_checkin_desc
  on public.kunjungan (check_in_at desc);

-- 3. Atomic RPC helpers for Check-in & Check-out
create or replace function public.checkin_supplier_visit(
  p_supplier_name text,
  p_company_name text,
  p_phone_number text,
  p_item_name text,
  p_ktp_guaranteed boolean,
  p_visitor_card_id text,
  p_check_in_officer_id text,
  p_check_in_officer_name text,
  p_vehicle_plate text default '',
  p_delivery_order_number text default '',
  p_item_quantity numeric default null,
  p_item_unit text default '',
  p_notes text default '',
  p_ktp_photo_path text default null,
  p_item_photo_path text default null,
  p_delivery_order_photo_path text default null,
  p_vehicle_photo_path text default null
)
returns public.kunjungan
language plpgsql
security invoker
as $$
declare
  v_card public.kartu_visitor;
  v_visit public.kunjungan;
begin
  select * into v_card
  from public.kartu_visitor
  where id = p_visitor_card_id
  for update;

  if not found then
    raise exception 'Kartu VISITOR tidak ditemukan';
  end if;

  if v_card.status <> 'tersedia' then
    raise exception 'Kartu VISITOR % sedang tidak tersedia (status: %)', v_card.card_number, v_card.status;
  end if;

  insert into public.kunjungan (
    supplier_name, company_name, phone_number, item_name,
    ktp_guaranteed, visitor_card_id, visitor_card_number,
    status, check_in_officer_id, check_in_officer_name,
    vehicle_plate, delivery_order_number, item_quantity, item_unit, notes,
    ktp_photo_path, item_photo_path, delivery_order_photo_path, vehicle_photo_path
  ) values (
    p_supplier_name, p_company_name, p_phone_number, p_item_name,
    p_ktp_guaranteed, v_card.id, v_card.card_number,
    'dipinjam', p_check_in_officer_id, p_check_in_officer_name,
    coalesce(p_vehicle_plate, ''), coalesce(p_delivery_order_number, ''),
    p_item_quantity, coalesce(p_item_unit, ''), coalesce(p_notes, ''),
    p_ktp_photo_path, p_item_photo_path, p_delivery_order_photo_path, p_vehicle_photo_path
  ) returning * into v_visit;

  update public.kartu_visitor
  set status = 'dipinjam',
      active_visit_id = v_visit.id,
      updated_at = now()
  where id = v_card.id;

  return v_visit;
end;
$$;

create or replace function public.checkout_supplier_visit(
  p_visit_id uuid,
  p_check_out_officer_id text,
  p_check_out_officer_name text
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
      ktp_returned = true,
      card_returned = true,
      updated_at = now()
  where id = p_visit_id
  returning * into v_visit;

  update public.kartu_visitor
  set status = 'tersedia',
      active_visit_id = null,
      updated_at = now()
  where id = v_visit.visitor_card_id;

  return v_visit;
end;
$$;

-- 4. Row Level Security (Firebase Third-Party Auth JWT: role = authenticated)
alter table public.kartu_visitor enable row level security;
alter table public.kunjungan enable row level security;

create policy "authenticated_read_cards"
  on public.kartu_visitor for select to authenticated using (true);

create policy "authenticated_write_cards"
  on public.kartu_visitor for all to authenticated using (true) with check (true);

create policy "authenticated_read_visits"
  on public.kunjungan for select to authenticated using (true);

create policy "authenticated_write_visits"
  on public.kunjungan for all to authenticated using (true) with check (true);

-- 5. Private Storage Bucket for Internal Evidence Photos (KTP, Barang, Surat Jalan, Plat)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'visit-evidence',
  'visit-evidence',
  false,
  2097152, -- 2 MB max after compression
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
