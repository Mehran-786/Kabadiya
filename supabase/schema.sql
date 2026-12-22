-- =====================================================================
-- Kabadiya - Supabase schema (PostgreSQL)
-- Run this whole file once in: Supabase Dashboard > SQL Editor > New query.
-- It is safe to run again (it drops and re-creates functions/policies).
-- Contents: 1 tables, 2 helper functions, 3 RPC functions (atomic
-- operations), 4 Row Level Security policies, 5 storage bucket, 6 starter rates.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TABLES
-- ---------------------------------------------------------------------

-- One row per person. id is the same id Supabase Auth gives the user.
create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  full_name text not null default '',
  phone text not null default '',
  role text not null default 'household'
    check (role in ('household','business','collector','admin')),
  verification_status text not null default 'pending'
    check (verification_status in ('pending','approved','rejected')),
  business_name text,
  business_type text,
  created_at timestamptz not null default now()
);

-- Admin sets rates. The newest row of each material is today's rate.
create table if not exists rates (
  id bigint generated always as identity primary key,
  material text not null check (material in
    ('paper','books','cardboard','plastic','iron','aluminium','copper','ewaste')),
  rate_per_kg numeric(12,2) not null check (rate_per_kg > 0),
  set_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

-- A scrap listing by a household or business.
create table if not exists listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references profiles(id) on delete cascade,
  status text not null default 'open' check (status in
    ('open','accepted','on_the_way','arrived','weighed','disputed','completed','cancelled','expired')),
  area text not null default '',
  city text not null default '',
  approx_lat numeric(8,2) not null,   -- rounded pin (about 1 km) shown to all collectors
  approx_lng numeric(8,2) not null,
  bidding_closes_at timestamptz not null,
  accepted_bid_id uuid,               -- filled when the seller accepts a bid
  total_amount numeric(12,2),         -- filled after weighing
  schedule_id uuid,                   -- set when created from a weekly schedule
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- The exact address: only the seller, the chosen collector and admin can read it.
create table if not exists listing_locations (
  listing_id uuid primary key references listings(id) on delete cascade,
  lat double precision not null,
  lng double precision not null,
  address text not null,
  landmark text not null default '',
  gate_note text not null default ''
);

create table if not exists listing_items (
  id bigint generated always as identity primary key,
  listing_id uuid not null references listings(id) on delete cascade,
  material text not null check (material in
    ('paper','books','cardboard','plastic','iron','aluminium','copper','ewaste')),
  label text not null default '',
  est_min_kg numeric(10,2) not null check (est_min_kg >= 0),
  est_max_kg numeric(10,2) not null check (est_max_kg >= est_min_kg),
  accepted_rate numeric(12,2),        -- copied from the accepted bid
  final_weight_kg numeric(10,2),      -- entered by the collector at the door
  unique (listing_id, material)
);

-- Photos of the scrap (the file itself is in Supabase Storage).
create table if not exists listing_photos (
  id bigint generated always as identity primary key,
  listing_id uuid not null references listings(id) on delete cascade,
  path text not null,                 -- path inside the 'listing-photos' bucket
  angle text not null default 'other'
    check (angle in ('top','bottom','left','right','gate','collage','other')),
  created_at timestamptz not null default now()
);

-- Timeline shown on the listing page (open, accepted, on_the_way ...).
create table if not exists listing_events (
  id bigint generated always as identity primary key,
  listing_id uuid not null references listings(id) on delete cascade,
  status text not null,
  note text not null default '',
  actor_id uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists bids (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references listings(id) on delete cascade,
  collector_id uuid not null references profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','rejected')),
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (listing_id, collector_id)   -- one bid per collector, bidding again replaces it
);

create table if not exists bid_items (
  id bigint generated always as identity primary key,
  bid_id uuid not null references bids(id) on delete cascade,
  material text not null,
  rate_per_kg numeric(12,2) not null check (rate_per_kg > 0),
  unique (bid_id, material)
);

create table if not exists messages (
  id bigint generated always as identity primary key,
  listing_id uuid not null references listings(id) on delete cascade,
  sender_id uuid not null references profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  read_at timestamptz,
  created_at timestamptz not null default now()
);

-- The ledger is the truth: balance = sum(amount). No second balance table.
create table if not exists wallet_ledger (
  id bigint generated always as identity primary key,
  user_id uuid not null references profiles(id) on delete cascade,
  amount numeric(12,2) not null,      -- + money in, - money out
  kind text not null check (kind in ('topup','withdraw','payout','sale')),
  note text not null default '',
  payment_id uuid,
  created_at timestamptz not null default now()
);

-- One payment per listing.
create table if not exists payments (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null unique references listings(id) on delete cascade,
  seller_id uuid not null references profiles(id),
  collector_id uuid not null references profiles(id),
  amount numeric(12,2) not null,
  created_at timestamptz not null default now()
);

create table if not exists disputes (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references listings(id) on delete cascade,
  raised_by uuid not null references profiles(id),
  reason text not null check (char_length(reason) >= 10),
  status text not null default 'open' check (status in ('open','resolved')),
  outcome text check (outcome in ('payout','cancel')),
  resolution_note text not null default '',
  resolved_by uuid references profiles(id),
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index if not exists one_open_dispute on disputes(listing_id) where status = 'open';

create table if not exists ratings (
  id bigint generated always as identity primary key,
  listing_id uuid not null unique references listings(id) on delete cascade,
  seller_id uuid not null references profiles(id),
  collector_id uuid not null references profiles(id),
  rating int not null check (rating between 1 and 5),
  comment text not null default '',
  created_at timestamptz not null default now()
);

-- Weekly repeat pickups (business sellers). Items are kept as a small JSON list.
create table if not exists schedules (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references profiles(id) on delete cascade,
  weekday int not null check (weekday between 0 and 6),   -- 0 = Sunday
  items jsonb not null,               -- [{material,label,est_min_kg,est_max_kg}]
  address text not null,
  area text not null default '',
  city text not null default '',
  landmark text not null default '',
  gate_note text not null default '',
  lat double precision not null,
  lng double precision not null,
  active boolean not null default true,
  last_created_on date,
  created_at timestamptz not null default now()
);

-- In-app notifications (bid received, bid accepted, payment, verification ...).
create table if not exists notifications (
  id bigint generated always as identity primary key,
  user_id uuid not null references profiles(id) on delete cascade,
  kind text not null,
  title text not null,
  body text not null default '',
  listing_id uuid,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- Admin activity log (written by the functions below, read by admin only).
create table if not exists activity_log (
  id bigint generated always as identity primary key,
  user_id uuid,
  role text,
  action text not null,
  detail text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists idx_listings_seller on listings(seller_id, created_at desc);
create index if not exists idx_listings_status on listings(status, bidding_closes_at);
create index if not exists idx_bids_listing on bids(listing_id);
create index if not exists idx_messages_listing on messages(listing_id, id);
create index if not exists idx_ledger_user on wallet_ledger(user_id, id desc);
create index if not exists idx_notif_user on notifications(user_id, id desc);

-- Safe views: any signed-in user can see names and ratings, never emails/phones.
create or replace view public_profiles as
  select id, full_name, role, business_name from profiles;

create or replace view collector_ratings as
  select collector_id, round(avg(rating)::numeric, 2) as rating_avg, count(*)::int as rating_count
  from ratings group by collector_id;

-- Newest rate of each material.
create or replace view current_rates as
  select distinct on (material) id, material, rate_per_kg, created_at
  from rates order by material, created_at desc, id desc;

-- ---------------------------------------------------------------------
-- 2. HELPER FUNCTIONS (security definer = they can look past RLS safely)
-- ---------------------------------------------------------------------

create or replace function is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function owns_listing(l uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from listings where id = l and seller_id = auth.uid());
$$;

create or replace function has_bid_on(l uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from bids where listing_id = l and collector_id = auth.uid());
$$;

-- The seller or the collector whose bid was accepted.
create or replace function is_party(l uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from listings li
    left join bids b on b.id = li.accepted_bid_id
    where li.id = l and (li.seller_id = auth.uid() or b.collector_id = auth.uid()));
$$;

create or replace function is_approved_collector() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles
    where id = auth.uid() and role = 'collector' and verification_status = 'approved');
$$;

create or replace function can_see_listing(l uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select is_admin() or owns_listing(l) or has_bid_on(l) or is_party(l)
    or (is_approved_collector() and exists (
          select 1 from listings where id = l and status = 'open' and bidding_closes_at > now()));
$$;

create or replace function my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid();
$$;

create or replace function notify(p_user uuid, p_kind text, p_title text, p_body text, p_listing uuid)
returns void language sql security definer set search_path = public as $$
  insert into notifications(user_id, kind, title, body, listing_id) values (p_user, p_kind, p_title, p_body, p_listing);
$$;

create or replace function log_act(p_user uuid, p_action text, p_detail text)
returns void language sql security definer set search_path = public as $$
  insert into activity_log(user_id, role, action, detail)
  values (p_user, (select role from profiles where id = p_user), p_action, p_detail);
$$;

-- Moves a listing from one status to the next and writes a timeline event.
-- "where status = p_from" means two people can never both succeed.
create or replace function change_status(p_listing uuid, p_from text, p_to text, p_actor uuid, p_note text)
returns void language plpgsql security definer set search_path = public as $$
begin
  update listings set status = p_to, updated_at = now() where id = p_listing and status = p_from;
  if not found then raise exception 'This listing has just changed. Please refresh.'; end if;
  insert into listing_events(listing_id, status, note, actor_id) values (p_listing, p_to, p_note, p_actor);
  perform log_act(p_actor, 'listing ' || p_to, p_listing::text);
end $$;

-- Puts money in or out of a wallet. Returns false when the balance is too low.
-- The profile row is locked first so two payments cannot overdraw a wallet.
create or replace function move_money(p_user uuid, p_amount numeric, p_kind text, p_note text, p_payment uuid)
returns boolean language plpgsql security definer set search_path = public as $$
declare bal numeric;
begin
  perform 1 from profiles where id = p_user for update;
  select coalesce(sum(amount), 0) into bal from wallet_ledger where user_id = p_user;
  if p_amount < 0 and bal + p_amount < 0 then return false; end if;
  insert into wallet_ledger(user_id, amount, kind, note, payment_id)
  values (p_user, round(p_amount, 2), p_kind, p_note, p_payment);
  return true;
end $$;

-- Collector pays, seller receives, listing completes: all or nothing.
create or replace function do_payout(p_listing uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare l listings; v_collector uuid; v_id uuid;
begin
  select * into l from listings where id = p_listing for update;
  select id into v_id from payments where listing_id = p_listing;
  if v_id is not null then return v_id; end if;
  if l.status not in ('weighed','disputed') then raise exception 'This listing is not waiting for approval'; end if;
  select collector_id into v_collector from bids where id = l.accepted_bid_id;
  if v_collector is null then raise exception 'No accepted collector for this listing'; end if;
  v_id := gen_random_uuid();
  if not move_money(v_collector, -l.total_amount, 'payout', 'Paid for pickup', v_id) then
    raise exception 'Collector wallet balance is too low for this payout (needs Rs %)', l.total_amount;
  end if;
  perform move_money(l.seller_id, l.total_amount, 'sale', 'Scrap sale', v_id);
  insert into payments(id, listing_id, seller_id, collector_id, amount)
  values (v_id, l.id, l.seller_id, v_collector, l.total_amount);
  perform change_status(l.id, l.status, 'completed', l.seller_id, 'Payment released');
  perform notify(l.seller_id, 'payment', 'Payment received', 'Rs ' || l.total_amount || ' added to your wallet', l.id);
  perform notify(v_collector, 'payment', 'Payment sent', 'Rs ' || l.total_amount || ' paid for the pickup', l.id);
  return v_id;
end $$;

-- ---------------------------------------------------------------------
-- 3. NEW USER TRIGGER + RPC FUNCTIONS CALLED FROM THE APP
-- ---------------------------------------------------------------------

-- Creates the profile row when someone signs up (role cannot be 'admin' here).
create or replace function handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_role text;
begin
  v_role := coalesce(new.raw_user_meta_data->>'role', 'household');
  if v_role not in ('household','business','collector') then v_role := 'household'; end if;
  insert into profiles(id, email, full_name, phone, role, verification_status, business_name, business_type)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.raw_user_meta_data->>'phone', ''), v_role,
    case when v_role = 'household' then 'approved' else 'pending' end,
    case when v_role = 'business' then coalesce(new.raw_user_meta_data->>'business_name', '') end,
    case when v_role = 'business' then coalesce(new.raw_user_meta_data->>'business_type', '') end);
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function handle_new_user();

-- Stops normal users from changing their own role or approval status.
create or replace function protect_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then
    new.role := old.role;
    new.verification_status := old.verification_status;
    new.email := old.email;
  end if;
  return new;
end $$;
drop trigger if exists protect_profile_trg on profiles;
create trigger protect_profile_trg before update on profiles
  for each row execute function protect_profile();

-- create_listing(payload): payload is JSON like
-- {"lat":33.7,"lng":72.9,"address":"..","area":"..","city":"..","landmark":"..","gate_note":"..",
--  "items":[{"material":"paper","label":"newspapers","est_min_kg":8,"est_max_kg":12}], "schedule_id":null}
create or replace function create_listing(p jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; v_id uuid := gen_random_uuid(); it jsonb; v_lat double precision; v_lng double precision;
begin
  select * into me from profiles where id = auth.uid();
  if me.role not in ('household','business') then raise exception 'Only households and businesses can list scrap'; end if;
  if me.verification_status <> 'approved' then raise exception 'Your account is waiting for admin approval'; end if;
  v_lat := (p->>'lat')::double precision; v_lng := (p->>'lng')::double precision;
  if v_lat is null or v_lng is null or (v_lat = 0 and v_lng = 0) then raise exception 'Please drop a valid map pin'; end if;
  if jsonb_array_length(p->'items') < 1 or jsonb_array_length(p->'items') > 8 then raise exception 'Add 1 to 8 items'; end if;
  if char_length(coalesce(p->>'address', '')) < 5 then raise exception 'Enter the full address'; end if;
  insert into listings(id, seller_id, area, city, approx_lat, approx_lng, bidding_closes_at, schedule_id)
  values (v_id, me.id, coalesce(p->>'area', ''), coalesce(p->>'city', ''),
          round(v_lat::numeric, 2), round(v_lng::numeric, 2), now() + interval '24 hours',
          nullif(p->>'schedule_id', '')::uuid);
  insert into listing_locations(listing_id, lat, lng, address, landmark, gate_note)
  values (v_id, v_lat, v_lng, p->>'address', coalesce(p->>'landmark', ''), coalesce(p->>'gate_note', ''));
  for it in select * from jsonb_array_elements(p->'items') loop
    insert into listing_items(listing_id, material, label, est_min_kg, est_max_kg)
    values (v_id, it->>'material', coalesce(it->>'label', ''),
            (it->>'est_min_kg')::numeric, (it->>'est_max_kg')::numeric);
  end loop;
  insert into listing_events(listing_id, status, note, actor_id) values (v_id, 'open', 'Listing created', me.id);
  perform log_act(me.id, 'listing created', v_id::text);
  return v_id;
end $$;

-- place_bid(listing, [{"material":"paper","rate_per_kg":40}], note)
create or replace function place_bid(p_listing uuid, p_items jsonb, p_note text) returns uuid
language plpgsql security definer set search_path = public as $$
declare l listings; v_bid uuid; it jsonb; n_items int; n_given int;
begin
  if not is_approved_collector() then raise exception 'Your collector account is not approved yet'; end if;
  select * into l from listings where id = p_listing for update;
  if not found then raise exception 'Listing not found'; end if;
  if l.status <> 'open' or l.bidding_closes_at <= now() then raise exception 'Bidding is closed for this listing'; end if;
  select count(*) into n_items from listing_items where listing_id = p_listing;
  select count(distinct x->>'material') into n_given from jsonb_array_elements(p_items) x
    where exists (select 1 from listing_items where listing_id = p_listing and material = x->>'material');
  if n_given <> n_items or jsonb_array_length(p_items) <> n_items then
    raise exception 'Give exactly one rate for every material in the listing';
  end if;
  insert into bids(listing_id, collector_id, note) values (p_listing, auth.uid(), coalesce(p_note, ''))
  on conflict (listing_id, collector_id)
  do update set note = excluded.note, status = 'pending', updated_at = now()
  returning id into v_bid;
  delete from bid_items where bid_id = v_bid;
  for it in select * from jsonb_array_elements(p_items) loop
    insert into bid_items(bid_id, material, rate_per_kg) values (v_bid, it->>'material', (it->>'rate_per_kg')::numeric);
  end loop;
  perform notify(l.seller_id, 'bid_received', 'New bid received', 'A collector placed a bid on your listing', p_listing);
  perform log_act(auth.uid(), 'bid placed', p_listing::text);
  return v_bid;
end $$;

create or replace function withdraw_bid(p_listing uuid) returns void
language plpgsql security definer set search_path = public as $$
declare b bids;
begin
  select * into b from bids where listing_id = p_listing and collector_id = auth.uid();
  if not found then raise exception 'Bid not found'; end if;
  if b.status <> 'pending' then raise exception 'Only pending bids can be withdrawn'; end if;
  update bids set status = 'rejected', updated_at = now() where id = b.id;
end $$;

-- accept_bid: listing becomes accepted, the bid rates are copied into the items,
-- other bids are rejected. All in one transaction (a Postgres function is one).
create or replace function accept_bid(p_listing uuid, p_bid uuid) returns void
language plpgsql security definer set search_path = public as $$
declare l listings; b bids;
begin
  select * into l from listings where id = p_listing for update;
  if not found or l.seller_id <> auth.uid() then raise exception 'Only the seller can accept a bid'; end if;
  if l.status <> 'open' then raise exception 'This listing already has an accepted bid or is closed'; end if;
  select * into b from bids where id = p_bid and listing_id = p_listing;
  if not found then raise exception 'This bid is not for this listing'; end if;
  if b.status <> 'pending' then raise exception 'This bid was withdrawn or is no longer available'; end if;
  update listing_items li set accepted_rate = bi.rate_per_kg
    from bid_items bi where bi.bid_id = b.id and bi.material = li.material and li.listing_id = p_listing;
  update listings set accepted_bid_id = b.id where id = p_listing;
  perform change_status(p_listing, 'open', 'accepted', auth.uid(), 'Bid accepted');
  update bids set status = 'accepted', updated_at = now() where id = b.id;
  update bids set status = 'rejected', updated_at = now() where listing_id = p_listing and id <> b.id;
  perform notify(b.collector_id, 'bid_accepted', 'Your bid was accepted', 'Open the job to see the exact address', p_listing);
end $$;

-- set_status: on_the_way / arrived (collector) or cancelled (seller/admin)
create or replace function set_status(p_listing uuid, p_status text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare l listings; v_collector uuid;
begin
  select * into l from listings where id = p_listing for update;
  if not found then raise exception 'Listing not found'; end if;
  select collector_id into v_collector from bids where id = l.accepted_bid_id;
  if p_status = 'cancelled' then
    if is_admin() then
      if l.status in ('completed','cancelled','expired') then raise exception 'This listing is already closed'; end if;
    elsif l.seller_id <> auth.uid() then raise exception 'Only the seller can cancel this listing';
    elsif l.status not in ('open','accepted') then raise exception 'You can only cancel before the collector is on the way';
    end if;
    perform change_status(p_listing, l.status, 'cancelled', auth.uid(), coalesce(p_note, ''));
    update bids set status = 'rejected', updated_at = now() where listing_id = p_listing;
    if v_collector is not null then
      perform notify(v_collector, 'cancelled', 'Pickup cancelled', 'The seller cancelled this listing', p_listing);
    end if;
  elsif p_status in ('on_the_way','arrived') then
    if v_collector is distinct from auth.uid() then raise exception 'Only the chosen collector can do this'; end if;
    if p_status = 'on_the_way' and l.status <> 'accepted' then raise exception 'Listing must be accepted first'; end if;
    if p_status = 'arrived' and l.status <> 'on_the_way' then raise exception 'Mark on the way first'; end if;
    perform change_status(p_listing, l.status, p_status, auth.uid(), coalesce(p_note, ''));
    perform notify(l.seller_id, 'pickup', case p_status when 'on_the_way' then 'Collector is on the way' else 'Collector has arrived' end, '', p_listing);
  else
    raise exception 'Unknown status';
  end if;
end $$;

-- submit_weights(listing, [{"material":"paper","weight_kg":10.5}])
create or replace function submit_weights(p_listing uuid, p_weights jsonb) returns numeric
language plpgsql security definer set search_path = public as $$
declare l listings; v_collector uuid; w jsonb; v_total numeric; n_items int;
begin
  select * into l from listings where id = p_listing for update;
  if not found then raise exception 'Listing not found'; end if;
  select collector_id into v_collector from bids where id = l.accepted_bid_id;
  if v_collector is distinct from auth.uid() then raise exception 'Only the chosen collector can submit weights'; end if;
  if l.status <> 'arrived' then raise exception 'Weights can be submitted only after arriving'; end if;
  select count(*) into n_items from listing_items where listing_id = p_listing;
  if jsonb_array_length(p_weights) <> n_items then raise exception 'Give exactly one weight for every material'; end if;
  for w in select * from jsonb_array_elements(p_weights) loop
    if (w->>'weight_kg')::numeric < 0 then raise exception 'Weight is not valid'; end if;
    update listing_items set final_weight_kg = round((w->>'weight_kg')::numeric, 2)
      where listing_id = p_listing and material = w->>'material';
    if not found then raise exception 'Unknown material %', w->>'material'; end if;
  end loop;
  select round(sum(final_weight_kg * accepted_rate), 2) into v_total from listing_items where listing_id = p_listing;
  update listings set total_amount = v_total where id = p_listing;
  perform change_status(p_listing, 'arrived', 'weighed', auth.uid(), 'Total Rs ' || v_total);
  perform notify(l.seller_id, 'weighed', 'Scrap weighed', 'Total Rs ' || v_total || '. Please approve the payment.', p_listing);
  return v_total;
end $$;

create or replace function approve_payout(p_listing uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare l listings;
begin
  select * into l from listings where id = p_listing for update;
  if not found or l.seller_id <> auth.uid() then raise exception 'Only the seller can approve this payment'; end if;
  if l.status = 'disputed' then raise exception 'Resolve the open dispute before approving payout'; end if;
  return do_payout(p_listing);
end $$;

create or replace function rate_pickup(p_listing uuid, p_rating int, p_comment text) returns void
language plpgsql security definer set search_path = public as $$
declare l listings; v_collector uuid;
begin
  select * into l from listings where id = p_listing;
  if not found or l.seller_id <> auth.uid() then raise exception 'You can only rate pickups of your own listings'; end if;
  if l.status <> 'completed' then raise exception 'You can rate only after the sale is completed'; end if;
  if exists (select 1 from ratings where listing_id = p_listing) then raise exception 'You already rated this pickup'; end if;
  select collector_id into v_collector from bids where id = l.accepted_bid_id;
  insert into ratings(listing_id, seller_id, collector_id, rating, comment)
  values (p_listing, l.seller_id, v_collector, p_rating, coalesce(p_comment, ''));
end $$;

create or replace function raise_dispute(p_listing uuid, p_reason text) returns uuid
language plpgsql security definer set search_path = public as $$
declare l listings; v_id uuid; v_other uuid; a record;
begin
  select * into l from listings where id = p_listing for update;
  if not found or not is_party(p_listing) then raise exception 'Only the seller or the chosen collector can raise a dispute'; end if;
  if l.status <> 'weighed' then raise exception 'A dispute can be raised only after weighing and before payment'; end if;
  if char_length(coalesce(p_reason, '')) < 10 then raise exception 'Describe the problem in at least 10 characters'; end if;
  insert into disputes(listing_id, raised_by, reason) values (p_listing, auth.uid(), p_reason) returning id into v_id;
  perform change_status(p_listing, 'weighed', 'disputed', auth.uid(), 'Dispute raised');
  select case when l.seller_id = auth.uid() then (select collector_id from bids where id = l.accepted_bid_id) else l.seller_id end into v_other;
  perform notify(v_other, 'dispute', 'A dispute was raised', p_reason, p_listing);
  for a in select id from profiles where role = 'admin' loop
    perform notify(a.id, 'dispute', 'New dispute to resolve', p_reason, p_listing);
  end loop;
  return v_id;
end $$;

create or replace function resolve_dispute(p_dispute uuid, p_outcome text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare d disputes;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  select * into d from disputes where id = p_dispute for update;
  if not found then raise exception 'Dispute not found'; end if;
  if d.status <> 'open' then raise exception 'This dispute is already resolved'; end if;
  if p_outcome = 'payout' then
    perform do_payout(d.listing_id);
  elsif p_outcome = 'cancel' then
    perform change_status(d.listing_id, 'disputed', 'cancelled', auth.uid(), 'Cancelled by admin after dispute');
    update bids set status = 'rejected', updated_at = now() where listing_id = d.listing_id;
  else
    raise exception 'Outcome must be payout or cancel';
  end if;
  update disputes set status = 'resolved', outcome = p_outcome, resolution_note = coalesce(p_note, ''),
    resolved_by = auth.uid(), resolved_at = now() where id = d.id;
  perform notify(d.raised_by, 'dispute', 'Your dispute was resolved', 'Outcome: ' || p_outcome, d.listing_id);
end $$;

-- Marks the other person's messages as read.
create or replace function mark_chat_read(p_listing uuid) returns void
language sql security definer set search_path = public as $$
  update messages set read_at = now()
  where listing_id = p_listing and read_at is null and sender_id <> auth.uid() and is_party(p_listing);
$$;

create or replace function send_message(p_listing uuid, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare l listings; v_other uuid;
begin
  select * into l from listings where id = p_listing;
  if not found or l.accepted_bid_id is null then raise exception 'Chat opens after a bid is accepted'; end if;
  if not is_party(p_listing) then raise exception 'Only the seller and the chosen collector can chat'; end if;
  if char_length(trim(coalesce(p_body, ''))) < 1 then raise exception 'Message is empty'; end if;
  insert into messages(listing_id, sender_id, body) values (p_listing, auth.uid(), trim(p_body));
  select case when l.seller_id = auth.uid() then (select collector_id from bids where id = l.accepted_bid_id) else l.seller_id end into v_other;
  perform notify(v_other, 'chat', 'New message', left(trim(p_body), 80), p_listing);
end $$;

create or replace function withdraw_money(p_amount numeric) returns numeric
language plpgsql security definer set search_path = public as $$
declare bal numeric;
begin
  if p_amount is null or p_amount < 1 then raise exception 'Enter an amount of at least 1'; end if;
  if not move_money(auth.uid(), -p_amount, 'withdraw', 'Withdrawal', null) then
    raise exception 'Not enough balance to withdraw this amount';
  end if;
  select coalesce(sum(amount), 0) into bal from wallet_ledger where user_id = auth.uid();
  return bal;
end $$;

create or replace function my_balance() returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0) from wallet_ledger where user_id = auth.uid();
$$;

-- Admin: add money to a user's wallet (this is how test balances are created).
create or replace function admin_top_up(p_user uuid, p_amount numeric) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  if p_amount is null or p_amount < 1 or p_amount > 10000000 then raise exception 'Amount must be between 1 and 10,000,000'; end if;
  perform move_money(p_user, p_amount, 'topup', 'Admin top-up', null);
  perform notify(p_user, 'payment', 'Wallet top-up', 'Rs ' || p_amount || ' added by admin', null);
  perform log_act(auth.uid(), 'wallet top-up', p_user::text);
end $$;

create or replace function admin_set_verification(p_user uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  if p_status not in ('approved','rejected','pending') then raise exception 'Status must be approved, rejected or pending'; end if;
  update profiles set verification_status = p_status where id = p_user;
  perform notify(p_user, 'verification', 'Account ' || p_status, 'An admin set your account to ' || p_status, null);
  perform log_act(auth.uid(), 'verification ' || p_status, p_user::text);
end $$;

-- Closes listings past 24 hours, or with no bid after 30 minutes.
-- The app calls it whenever a list screen opens; it is safe to call many times.
create or replace function expire_listings() returns int
language plpgsql security definer set search_path = public as $$
declare r record; n int := 0;
begin
  for r in select id from listings where status = 'open' and
      (bidding_closes_at <= now() or (created_at <= now() - interval '30 minutes'
        and not exists (select 1 from bids where listing_id = listings.id)))
      for update skip locked loop
    perform change_status(r.id, 'open', 'expired', null, 'Expired automatically');
    update bids set status = 'rejected', updated_at = now() where listing_id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

-- Weekly schedules: creates today's listings for the caller's due schedules.
create or replace function create_recurring_listings() returns int
language plpgsql security definer set search_path = public as $$
declare s schedules; n int := 0; v_id uuid;
begin
  for s in select * from schedules where seller_id = auth.uid() and active
      and weekday = extract(dow from now())::int
      and (last_created_on is null or last_created_on < current_date) loop
    if exists (select 1 from profiles where id = s.seller_id and verification_status = 'approved') then
      v_id := create_listing(jsonb_build_object(
        'lat', s.lat, 'lng', s.lng, 'address', s.address, 'area', s.area, 'city', s.city,
        'landmark', s.landmark, 'gate_note', s.gate_note, 'items', s.items, 'schedule_id', s.id));
      update schedules set last_created_on = current_date where id = s.id;
      n := n + 1;
    end if;
  end loop;
  return n;
end $$;

-- Statistics (JSON) for the seller dashboard and the admin analytics page.
create or replace function seller_stats() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'completed_count', (select count(*) from payments where seller_id = auth.uid()),
    'total_amount', (select coalesce(sum(amount), 0) from payments where seller_id = auth.uid()),
    'total_kg', (select coalesce(sum(li.final_weight_kg), 0) from listing_items li join listings l on l.id = li.listing_id
                 where l.seller_id = auth.uid() and l.status = 'completed'),
    'open_listings', (select count(*) from listings where seller_id = auth.uid()
                      and status not in ('completed','cancelled','expired')),
    'by_material', coalesce((select jsonb_agg(jsonb_build_object('material', material, 'kg', kg, 'amount', amt) order by material)
      from (select li.material, sum(li.final_weight_kg) kg, sum(li.final_weight_kg * li.accepted_rate) amt
            from listing_items li join listings l on l.id = li.listing_id
            where l.seller_id = auth.uid() and l.status = 'completed' group by li.material) t), '[]'::jsonb));
$$;

create or replace function admin_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  return jsonb_build_object(
    'users_by_role', coalesce((select jsonb_object_agg(role, n) from (select role, count(*) n from profiles group by role) t), '{}'::jsonb),
    'pending_verifications', (select count(*) from profiles where verification_status = 'pending'),
    'listings_by_status', coalesce((select jsonb_object_agg(status, n) from (select status, count(*) n from listings group by status) t), '{}'::jsonb),
    'completed_count', (select count(*) from payments),
    'completed_value', (select coalesce(sum(amount), 0) from payments),
    'open_disputes', (select count(*) from disputes where status = 'open'),
    'kg_by_material', coalesce((select jsonb_agg(jsonb_build_object('material', material, 'kg', kg, 'amount', amt) order by material)
      from (select li.material, sum(li.final_weight_kg) kg, sum(li.final_weight_kg * li.accepted_rate) amt
            from listing_items li join listings l on l.id = li.listing_id
            where l.status = 'completed' group by li.material) t), '[]'::jsonb),
    'sales_by_day', coalesce((select jsonb_agg(jsonb_build_object('day', d, 'count', n, 'amount', amt) order by d)
      from (select to_char(created_at, 'YYYY-MM-DD') d, count(*) n, sum(amount) amt from payments
            where created_at > now() - interval '30 days' group by 1) t), '[]'::jsonb),
    -- "AI estimate accuracy": the seller's estimated range compared with the real weight.
    'estimate_accuracy', (select jsonb_build_object(
        'count', count(*),
        'avg_abs_error_pct', coalesce(round(avg(case when final_weight_kg = 0 then 100
            else abs((est_min_kg + est_max_kg) / 2 - final_weight_kg) / final_weight_kg * 100 end), 2), 0),
        'within_range_pct', coalesce(round(avg(case when final_weight_kg between est_min_kg and est_max_kg then 100 else 0 end), 2), 0))
      from listing_items where final_weight_kg is not null));
end $$;

-- ---------------------------------------------------------------------
-- 4. ROW LEVEL SECURITY
-- The app only uses the anon key. These policies are what protect the data.
-- Writes that move money or change listing status have NO table policy:
-- they are only possible through the functions above.
-- ---------------------------------------------------------------------
alter table profiles enable row level security;
alter table rates enable row level security;
alter table listings enable row level security;
alter table listing_locations enable row level security;
alter table listing_items enable row level security;
alter table listing_photos enable row level security;
alter table listing_events enable row level security;
alter table bids enable row level security;
alter table bid_items enable row level security;
alter table messages enable row level security;
alter table wallet_ledger enable row level security;
alter table payments enable row level security;
alter table disputes enable row level security;
alter table ratings enable row level security;
alter table schedules enable row level security;
alter table notifications enable row level security;
alter table activity_log enable row level security;

drop policy if exists profiles_select on profiles;
create policy profiles_select on profiles for select to authenticated using (id = auth.uid() or is_admin());
drop policy if exists profiles_update on profiles;
create policy profiles_update on profiles for update to authenticated
  using (id = auth.uid() or is_admin()) with check (id = auth.uid() or is_admin());

drop policy if exists rates_select on rates;
create policy rates_select on rates for select to anon, authenticated using (true);
drop policy if exists rates_insert on rates;
create policy rates_insert on rates for insert to authenticated with check (is_admin());
drop policy if exists rates_delete on rates;
create policy rates_delete on rates for delete to authenticated using (is_admin());

drop policy if exists listings_select on listings;
create policy listings_select on listings for select to authenticated using (can_see_listing(id));

drop policy if exists loc_select on listing_locations;
create policy loc_select on listing_locations for select to authenticated
  using (is_admin() or is_party(listing_id));

drop policy if exists items_select on listing_items;
create policy items_select on listing_items for select to authenticated using (can_see_listing(listing_id));

drop policy if exists photos_select on listing_photos;
create policy photos_select on listing_photos for select to authenticated using (can_see_listing(listing_id));
drop policy if exists photos_insert on listing_photos;
create policy photos_insert on listing_photos for insert to authenticated with check (owns_listing(listing_id));
drop policy if exists photos_delete on listing_photos;
create policy photos_delete on listing_photos for delete to authenticated using (owns_listing(listing_id));

drop policy if exists events_select on listing_events;
create policy events_select on listing_events for select to authenticated using (can_see_listing(listing_id));

-- Sealed bids: a collector sees only their own bid, the seller sees all bids on their listing.
drop policy if exists bids_select on bids;
create policy bids_select on bids for select to authenticated
  using (collector_id = auth.uid() or owns_listing(listing_id) or is_admin());
drop policy if exists bid_items_select on bid_items;
create policy bid_items_select on bid_items for select to authenticated
  using (exists (select 1 from bids b where b.id = bid_id
    and (b.collector_id = auth.uid() or owns_listing(b.listing_id) or is_admin())));

drop policy if exists messages_select on messages;
create policy messages_select on messages for select to authenticated using (is_party(listing_id) or is_admin());

drop policy if exists ledger_select on wallet_ledger;
create policy ledger_select on wallet_ledger for select to authenticated using (user_id = auth.uid() or is_admin());

drop policy if exists payments_select on payments;
create policy payments_select on payments for select to authenticated
  using (seller_id = auth.uid() or collector_id = auth.uid() or is_admin());

drop policy if exists disputes_select on disputes;
create policy disputes_select on disputes for select to authenticated using (is_party(listing_id) or is_admin());

drop policy if exists ratings_select on ratings;
create policy ratings_select on ratings for select to authenticated
  using (seller_id = auth.uid() or collector_id = auth.uid() or is_admin());

drop policy if exists schedules_all on schedules;
create policy schedules_all on schedules for all to authenticated
  using (seller_id = auth.uid())
  with check (seller_id = auth.uid() and exists (select 1 from profiles
    where id = auth.uid() and role = 'business' and verification_status = 'approved'));

drop policy if exists notif_select on notifications;
create policy notif_select on notifications for select to authenticated using (user_id = auth.uid());
drop policy if exists notif_update on notifications;
create policy notif_update on notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists notif_delete on notifications;
create policy notif_delete on notifications for delete to authenticated using (user_id = auth.uid());

drop policy if exists activity_select on activity_log;
create policy activity_select on activity_log for select to authenticated using (is_admin());

-- Views run with the owner's rights on purpose (they only expose safe columns).
grant select on public_profiles, collector_ratings to authenticated;
grant select on current_rates to anon, authenticated;

-- Functions: block anonymous users, allow signed-in users.
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
-- Internal helpers are not meant to be called from the app:
revoke execute on function move_money(uuid, numeric, text, text, uuid) from authenticated;
revoke execute on function do_payout(uuid) from authenticated;
revoke execute on function change_status(uuid, text, text, uuid, text) from authenticated;
revoke execute on function notify(uuid, text, text, text, uuid) from authenticated;
revoke execute on function log_act(uuid, text, text) from authenticated;

-- ---------------------------------------------------------------------
-- 5. STORAGE (listing photos)
-- Public bucket: photos can be shown with Image.network(publicUrl).
-- Files are saved as  <user id>/<listing id>/<random>.jpg  so a user can only
-- upload into their own folder.
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('listing-photos', 'listing-photos', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880;

drop policy if exists "photos upload own folder" on storage.objects;
create policy "photos upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'listing-photos' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "photos read" on storage.objects;
create policy "photos read" on storage.objects for select to anon, authenticated
  using (bucket_id = 'listing-photos');
drop policy if exists "photos delete own" on storage.objects;
create policy "photos delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'listing-photos' and (storage.foldername(name))[1] = auth.uid()::text);

-- ---------------------------------------------------------------------
-- 6. STARTER RATES (reference values, the admin can change them in the app)
-- ---------------------------------------------------------------------
insert into rates(material, rate_per_kg)
select m, r from (values ('paper',40),('books',30),('cardboard',25),('plastic',60),
  ('iron',90),('aluminium',250),('copper',1400),('ewaste',200)) v(m, r)
where not exists (select 1 from rates);

-- To make the first admin: sign up in the app, then run these 3 lines in the SQL Editor
-- (the trigger is switched off for a moment because the SQL Editor is not a logged-in admin):
--   alter table profiles disable trigger protect_profile_trg;
--   update profiles set role = 'admin', verification_status = 'approved' where email = 'you@example.com';
--   alter table profiles enable trigger protect_profile_trg;
