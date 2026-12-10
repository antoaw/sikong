-- ============================================================================
-- Skema Database Cloud Supabase untuk Project SiKong (V1.2 -> V2)
-- Tempel & jalankan skrip ini 1x di Supabase Dashboard -> SQL Editor.
-- ============================================================================

create table if not exists farmers (
  id text primary key,
  name text not null,
  farmer_group text,
  village text,
  timezone text default 'Asia/Makassar',
  photo_path text,
  total_land_ha double precision default 0.5,
  username text,
  password_hash text,
  require_login integer default 0,
  updated_at text not null,
  sync_status text default 'synced'
);

create table if not exists plots (
  id text primary key,
  farmer_id text not null,
  name text not null,
  area_ha double precision not null,
  soil_type text,
  soil_ph double precision,
  location_note text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists planting_cycles (
  id text primary key,
  plot_id text not null,
  name text not null,
  variety text,
  spacing_row_cm integer default 100,
  spacing_col_cm integer default 80,
  planting_date text not null,
  target_usage text,
  status text default 'aktif',
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists schedule_tasks (
  id text primary key,
  cycle_id text not null,
  title text not null,
  category text,
  due_date text not null,
  notes text,
  is_done integer default 0,
  notify_enabled integer default 1,
  notification_id integer not null,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists transactions (
  id text primary key,
  cycle_id text not null,
  type text not null,
  category text not null,
  amount_idr double precision not null,
  weight_kg double precision default 0,
  sales_channel text,
  tx_date text not null,
  note text,
  photos_json text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists pest_logs (
  id text primary key,
  cycle_id text not null,
  observed_at text not null,
  symptom_ids text,
  suspected_pest text,
  match_score integer default 0,
  photo_path text,
  photos_json text,
  ai_label text,
  action_taken text,
  note text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists inventory_items (
  id text primary key,
  name text not null,
  price_idr double precision not null,
  quantity integer not null,
  condition text default 'Baik',
  note text,
  photo_path text,
  photos_json text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists seed_stocks (
  id text primary key,
  seed_type text not null,
  quantity integer not null,
  origin text,
  price_idr double precision not null,
  condition text default 'Baik',
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists buyer_prices (
  id text primary key,
  buyer_name text not null,
  product_type text default 'Umbi Mentah',
  price_per_kg double precision not null,
  location text,
  whatsapp_phone text,
  recorded_at text not null,
  note text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists group_members (
  id text primary key,
  member_name text not null,
  area_ha double precision not null,
  variety text default 'Lokal',
  planting_date text not null,
  estimated_harvest_ton double precision default 0,
  whatsapp_phone text,
  note text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists beds (
  id text primary key,
  cycle_id text not null,
  bed_name text not null,
  plant_count integer not null,
  seed_variety text default 'Lokal',
  fertilizer_type text default 'Pupuk Kompos / Kandang',
  fertilizer_detail text,
  treatment_cost_idr double precision default 0,
  planted_date text not null,
  harvested_plants integer default 0,
  harvest_kg double precision default 0,
  harvest_price_per_kg double precision default 1800,
  quality_note text,
  photo_path text,
  photos_json text,
  note text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);

create table if not exists activity_logs (
  id text primary key,
  timestamp text not null,
  category text default 'sistem',
  action text default 'catatan',
  title text not null,
  detail text,
  updated_at text not null,
  deleted_at text,
  sync_status text default 'synced'
);
