-- =============================================
-- ERLC ECONOMY PLATFORM - SUPABASE SCHEMA
-- =============================================
-- Führe dieses SQL in deinem Supabase SQL Editor aus

-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- =============================================
-- PLATTFORM EBENE
-- =============================================

-- Alle registrierten ERLC Server
create table servers (
  id uuid primary key default uuid_generate_v4(),
  name text not null,
  description text,
  logo_url text,
  currency_name text not null default 'Dollar',
  currency_symbol text not null default '$',
  owner_id uuid,
  invite_code text unique default substr(md5(random()::text), 1, 8),
  starting_balance integer not null default 1000,
  tax_rate numeric(5,2) not null default 10.0,
  interest_rate numeric(5,2) not null default 2.0,
  npc_enabled boolean not null default true,
  npc_activity_level text not null default 'medium', -- low, medium, high
  max_price_multiplier numeric(5,2) default 10.0,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- Alle Spieler der Plattform
create table users (
  id uuid primary key default uuid_generate_v4(),
  roblox_username text not null unique,
  roblox_id text unique,
  display_name text,
  avatar_url text,
  is_platform_admin boolean default false,
  created_at timestamptz default now()
);

-- Welcher Spieler ist auf welchem Server + Rolle
create table server_members (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  user_id uuid references users(id) on delete cascade,
  role text not null default 'player', -- player, moderator, admin, owner
  joined_at timestamptz default now(),
  unique(server_id, user_id)
);

-- =============================================
-- WIRTSCHAFT PRO SERVER
-- =============================================

-- Bankkonto pro Spieler pro Server
create table accounts (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  user_id uuid references users(id) on delete cascade,
  balance numeric(12,2) not null default 0,
  cash numeric(12,2) not null default 0,
  savings numeric(12,2) not null default 0,
  is_frozen boolean default false,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(server_id, user_id)
);

-- Jede Transaktion
create table transactions (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  from_user_id uuid references users(id),
  to_user_id uuid references users(id),
  amount numeric(12,2) not null,
  type text not null, -- transfer, salary, tax, purchase, npc_sale, npc_purchase, interest, fine
  description text,
  reference_id uuid, -- z.B. shop_transaction_id
  created_at timestamptz default now()
);

-- Jobs pro Server
create table jobs (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  name text not null,
  description text,
  faction text, -- police, fire, ems, civilian, criminal
  salary numeric(10,2) not null,
  salary_interval_minutes integer not null default 30,
  max_employees integer default 20,
  requires_approval boolean default true,
  created_by uuid references users(id),
  created_at timestamptz default now()
);

-- Spieler-Jobs
create table player_jobs (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  user_id uuid references users(id) on delete cascade,
  job_id uuid references jobs(id) on delete cascade,
  status text not null default 'pending', -- pending, active, fired, resigned
  hired_at timestamptz,
  last_salary_at timestamptz,
  created_at timestamptz default now(),
  unique(server_id, user_id)
);

-- =============================================
-- SHOP SYSTEM
-- =============================================

-- Spieler-Shops
create table shops (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  owner_id uuid references users(id) on delete cascade,
  name text not null,
  description text,
  category text not null default 'general', -- food, weapons, vehicles, drugs, medical, general
  is_legal boolean default true,
  is_open boolean default true,
  open_time text default '00:00',
  close_time text default '23:59',
  rating numeric(3,2) default 0,
  total_ratings integer default 0,
  total_sales integer default 0,
  created_at timestamptz default now()
);

-- Items in Shops (Preise vom Verkäufer gesetzt)
create table shop_items (
  id uuid primary key default uuid_generate_v4(),
  shop_id uuid references shops(id) on delete cascade,
  server_id uuid references servers(id) on delete cascade,
  name text not null,
  description text,
  price numeric(10,2) not null,
  stock integer not null default 0,
  max_stock integer default 100,
  category text,
  is_available boolean default true,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- Käufe aus Shops
create table shop_transactions (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  shop_id uuid references shops(id),
  item_id uuid references shop_items(id),
  buyer_id uuid references users(id),
  quantity integer not null default 1,
  price_per_unit numeric(10,2) not null,
  total_amount numeric(10,2) not null,
  created_at timestamptz default now()
);

-- Shop Bewertungen
create table shop_reviews (
  id uuid primary key default uuid_generate_v4(),
  shop_id uuid references shops(id) on delete cascade,
  user_id uuid references users(id),
  rating integer check (rating between 1 and 5),
  comment text,
  created_at timestamptz default now(),
  unique(shop_id, user_id)
);

-- =============================================
-- NPC SYSTEM
-- =============================================

-- NPC Definitionen pro Server
create table npcs (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  name text not null,
  type text not null, -- buyer, seller, employer, blackmarket
  faction text, -- state, police, hospital, mafia
  budget numeric(12,2) not null default 10000,
  current_budget numeric(12,2) not null default 10000,
  is_active boolean default true,
  activity_chance integer default 50, -- % Chance pro Zyklus aktiv zu sein
  created_at timestamptz default now()
);

-- Was NPCs kaufen/verkaufen
create table npc_inventory (
  id uuid primary key default uuid_generate_v4(),
  npc_id uuid references npcs(id) on delete cascade,
  server_id uuid references servers(id) on delete cascade,
  item_name text not null,
  buy_price numeric(10,2), -- NPC kauft von Spieler
  sell_price numeric(10,2), -- NPC verkauft an Spieler
  stock integer default 0,
  max_stock integer default 50,
  is_legal boolean default true
);

-- NPC Aufträge an Spieler
create table npc_orders (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  npc_id uuid references npcs(id),
  assigned_to uuid references users(id),
  item_name text not null,
  quantity integer not null,
  reward numeric(10,2) not null,
  deadline timestamptz,
  status text default 'open', -- open, assigned, completed, expired
  created_at timestamptz default now(),
  completed_at timestamptz
);

-- NPC Transaktionen (Marktaktivität)
create table npc_transactions (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  npc_id uuid references npcs(id),
  user_id uuid references users(id),
  shop_id uuid references shops(id),
  type text not null, -- buy_from_player, sell_to_player, buy_from_shop
  item_name text,
  amount numeric(10,2) not null,
  created_at timestamptz default now()
);

-- =============================================
-- IMMOBILIEN (optional aber cool)
-- =============================================

create table properties (
  id uuid primary key default uuid_generate_v4(),
  server_id uuid references servers(id) on delete cascade,
  owner_id uuid references users(id),
  name text not null,
  type text not null, -- apartment, house, shop_space, warehouse
  price numeric(12,2) not null,
  monthly_rent numeric(10,2),
  is_for_sale boolean default false,
  is_for_rent boolean default false,
  created_at timestamptz default now()
);

-- =============================================
-- ROW LEVEL SECURITY
-- =============================================

alter table servers enable row level security;
alter table users enable row level security;
alter table server_members enable row level security;
alter table accounts enable row level security;
alter table transactions enable row level security;
alter table jobs enable row level security;
alter table player_jobs enable row level security;
alter table shops enable row level security;
alter table shop_items enable row level security;
alter table shop_transactions enable row level security;
alter table npcs enable row level security;
alter table npc_orders enable row level security;

-- Einfache Policies (anpassen nach Bedarf)
create policy "Alle können Server sehen" on servers for select using (true);
create policy "Alle können User sehen" on users for select using (true);
create policy "Alle können Members sehen" on server_members for select using (true);
create policy "Alle können Shops sehen" on shops for select using (true);
create policy "Alle können Shop Items sehen" on shop_items for select using (true);
create policy "Alle können Jobs sehen" on jobs for select using (true);
create policy "Alle können NPCs sehen" on npcs for select using (true);
create policy "Alle können NPC Orders sehen" on npc_orders for select using (true);
create policy "Alle können Accounts sehen" on accounts for select using (true);
create policy "Alle können Transaktionen sehen" on transactions for select using (true);
create policy "Alle können Player Jobs sehen" on player_jobs for select using (true);

-- Insert/Update Policies (Service Role macht den Rest)
create policy "Service kann alles" on servers for all using (true);
create policy "Service kann users alles" on users for all using (true);
create policy "Service kann members alles" on server_members for all using (true);
create policy "Service kann accounts alles" on accounts for all using (true);
create policy "Service kann transactions alles" on transactions for all using (true);
create policy "Service kann jobs alles" on jobs for all using (true);
create policy "Service kann player_jobs alles" on player_jobs for all using (true);
create policy "Service kann shops alles" on shops for all using (true);
create policy "Service kann shop_items alles" on shop_items for all using (true);
create policy "Service kann shop_transactions alles" on shop_transactions for all using (true);
create policy "Service kann npcs alles" on npcs for all using (true);
create policy "Service kann npc_orders alles" on npc_orders for all using (true);

-- =============================================
-- BEISPIEL DATEN
-- =============================================

-- Demo Server
insert into servers (name, description, currency_name, currency_symbol, starting_balance, tax_rate, npc_enabled)
values 
  ('Liberty County Official', 'Der originale ERLC Server', 'Liberty Dollar', '$', 2500, 12.5, true),
  ('German RP Server', 'Deutschsprachiger ERLC Server', 'Euro', '€', 1500, 19.0, true),
  ('Hardcore Realism RP', 'Maximaler Realismus', 'Dollar', '$', 500, 15.0, true);

-- Demo NPCs für Server 1
insert into npcs (server_id, name, type, faction, budget)
select id, 'Staatliches Warenhaus', 'seller', 'state', 50000 from servers where name = 'Liberty County Official';

insert into npcs (server_id, name, type, faction, budget)
select id, 'Police Supply', 'seller', 'police', 30000 from servers where name = 'Liberty County Official';

insert into npcs (server_id, name, type, faction, budget)
select id, 'Schwarzmarkt', 'blackmarket', 'mafia', 20000 from servers where name = 'Liberty County Official';
