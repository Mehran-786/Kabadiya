-- =====================================================================
-- Kabadiya - wallet top-ups, withdrawals with payout details, payment references.
-- Run this AFTER schema.sql, once, in Supabase Dashboard > SQL Editor.
-- Safe to run again.
-- Money rule: a wallet only changes inside these security-definer functions.
-- The app can read its own rows but can never insert/update money tables directly.
-- =====================================================================

-- 1. Table privileges (new Supabase projects do not grant these by default).
--    Row Level Security still decides which rows each user can see or change.
grant usage on schema public to anon, authenticated;
grant select on all tables in schema public to authenticated;
grant select on rates, current_rates to anon;
grant insert, delete on rates to authenticated;
grant insert, delete on listing_photos to authenticated;
grant insert, update, delete on schedules to authenticated;
grant update on profiles to authenticated;
grant update, delete on notifications to authenticated;
grant usage, select on all sequences in schema public to authenticated;

-- 2. Ledger: every row gets a readable reference (TOP-1A2B3C4D, PAY-..., WDR-...).
alter table wallet_ledger drop constraint if exists wallet_ledger_kind_check;
alter table wallet_ledger add constraint wallet_ledger_kind_check
  check (kind in ('topup','withdraw','payout','sale','refund'));
alter table wallet_ledger add column if not exists reference text;

create or replace function ledger_reference() returns trigger
language plpgsql as $$
begin
  if new.reference is null then
    new.reference := case new.kind when 'topup' then 'TOP' when 'withdraw' then 'WDR'
      when 'payout' then 'PAY' when 'sale' then 'SAL' else 'REF' end
      || '-' || upper(left(coalesce(new.payment_id, gen_random_uuid())::text, 8));
  end if;
  return new;
end $$;
drop trigger if exists ledger_reference_trg on wallet_ledger;
create trigger ledger_reference_trg before insert on wallet_ledger
  for each row execute function ledger_reference();
-- A top-up reference can be credited only once (second line of defence against double credit).
create unique index if not exists uniq_ledger_topup_ref on wallet_ledger(reference) where kind = 'topup';

alter table payments add column if not exists reference text;
alter table payments add column if not exists status text not null default 'paid';

-- 3. Top-up requests (collector -> admin).
create table if not exists topup_requests (
  id uuid primary key default gen_random_uuid(),
  collector_id uuid not null references profiles(id) on delete cascade,
  amount numeric(12,2) not null check (amount > 0 and amount <= 10000000),
  sender_name text not null check (char_length(trim(sender_name)) >= 2),
  transaction_id text not null check (char_length(trim(transaction_id)) >= 4),
  screenshot_path text not null,            -- file in the private 'topup-proofs' bucket
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reject_reason text not null default '',
  reviewed_by uuid references profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
-- The same payment (transaction id) cannot be used for two live requests.
create unique index if not exists uniq_topup_txn on topup_requests (lower(trim(transaction_id))) where status <> 'rejected';
create index if not exists idx_topup_collector on topup_requests(collector_id, created_at desc);
create index if not exists idx_topup_status on topup_requests(status, created_at desc);

-- 4. Withdrawals with the user's receiving account.
create table if not exists withdrawals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references profiles(id) on delete cascade,
  amount numeric(12,2) not null check (amount >= 1),
  method text not null check (method in ('easypaisa','jazzcash','bank')),
  account_title text not null,
  account_number text not null,
  bank_name text not null default '',
  status text not null default 'requested' check (status in ('requested','paid','rejected')),
  admin_reference text not null default '',  -- transfer id typed by the admin when paid
  reject_reason text not null default '',
  handled_by uuid references profiles(id) on delete set null,
  handled_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists idx_withdrawals_user on withdrawals(user_id, created_at desc);
create index if not exists idx_withdrawals_status on withdrawals(status, created_at desc);

alter table topup_requests enable row level security;
alter table withdrawals enable row level security;
drop policy if exists topup_select on topup_requests;
create policy topup_select on topup_requests for select to authenticated
  using (collector_id = auth.uid() or is_admin());
drop policy if exists withdrawals_select on withdrawals;
create policy withdrawals_select on withdrawals for select to authenticated
  using (user_id = auth.uid() or is_admin());
grant select on topup_requests, withdrawals to authenticated;

-- 5. Private storage bucket for payment screenshots (owner folder + admin can read).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('topup-proofs', 'topup-proofs', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = false, file_size_limit = 5242880;
drop policy if exists "proof upload own folder" on storage.objects;
create policy "proof upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'topup-proofs' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists "proof read own or admin" on storage.objects;
create policy "proof read own or admin" on storage.objects for select to authenticated
  using (bucket_id = 'topup-proofs' and ((storage.foldername(name))[1] = auth.uid()::text or is_admin()));

-- 6. Collector sends a top-up request. The wallet is NOT changed here.
create or replace function submit_topup(p_amount numeric, p_sender text, p_txn text, p_path text)
returns uuid language plpgsql security definer set search_path = public as $$
declare me profiles; v_id uuid; a record;
begin
  select * into me from profiles where id = auth.uid();
  if me.role is distinct from 'collector' then raise exception 'Only collectors can request a top-up'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'Amount must be greater than zero'; end if;
  if p_amount > 10000000 then raise exception 'Amount is too large'; end if;
  if char_length(trim(coalesce(p_sender, ''))) < 2 then raise exception 'Sender name is required'; end if;
  if char_length(trim(coalesce(p_txn, ''))) < 4 then raise exception 'Transaction ID is required'; end if;
  if coalesce(p_path, '') = '' or split_part(p_path, '/', 1) <> auth.uid()::text then
    raise exception 'Payment screenshot is required';
  end if;
  if exists (select 1 from topup_requests where lower(trim(transaction_id)) = lower(trim(p_txn)) and status <> 'rejected') then
    raise exception 'This transaction ID was already submitted';
  end if;
  insert into topup_requests(collector_id, amount, sender_name, transaction_id, screenshot_path)
  values (me.id, round(p_amount, 2), trim(p_sender), trim(p_txn), p_path) returning id into v_id;
  for a in select id from profiles where role = 'admin' loop
    perform notify(a.id, 'topup_request', 'New collector top-up request',
      me.full_name || ' requested Rs ' || round(p_amount, 2) || ' (txn ' || trim(p_txn) || ')', null);
  end loop;
  perform log_act(me.id, 'topup requested', v_id::text);
  return v_id;
end $$;

-- 7. Admin approves: the ONLY place a top-up credits the wallet. Row lock + status check
--    + unique reference make a double credit impossible.
create or replace function approve_topup(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare t topup_requests;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  select * into t from topup_requests where id = p_id for update;
  if not found then raise exception 'Request not found'; end if;
  if t.status <> 'pending' then raise exception 'This request was already %', t.status; end if;
  update topup_requests set status = 'approved', reviewed_by = auth.uid(), reviewed_at = now() where id = p_id;
  insert into wallet_ledger(user_id, amount, kind, note, reference)
  values (t.collector_id, t.amount, 'topup', 'Top-up approved (txn ' || t.transaction_id || ')',
          'TOP-' || upper(left(t.id::text, 8)));
  perform notify(t.collector_id, 'topup', 'Top-up approved', 'Rs ' || t.amount || ' was added to your wallet', null);
  perform log_act(auth.uid(), 'topup approved', p_id::text);
end $$;

create or replace function reject_topup(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare t topup_requests;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  if char_length(trim(coalesce(p_reason, ''))) < 3 then raise exception 'Please write a rejection reason'; end if;
  select * into t from topup_requests where id = p_id for update;
  if not found then raise exception 'Request not found'; end if;
  if t.status <> 'pending' then raise exception 'This request was already %', t.status; end if;
  update topup_requests set status = 'rejected', reject_reason = trim(p_reason),
    reviewed_by = auth.uid(), reviewed_at = now() where id = p_id;
  perform notify(t.collector_id, 'topup', 'Top-up rejected', 'Rs ' || t.amount || ' request rejected: ' || trim(p_reason), null);
  perform log_act(auth.uid(), 'topup rejected', p_id::text);
end $$;

-- 8. Withdrawal: money leaves the wallet at once (so it cannot be spent twice);
--    the admin sends it to the account and marks it paid, or rejects (refund).
drop function if exists withdraw_money(numeric);
create or replace function request_withdrawal(p_amount numeric, p_method text, p_title text, p_number text, p_bank text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid := gen_random_uuid(); v_num text := regexp_replace(coalesce(p_number, ''), '[[:space:]]', '', 'g');
begin
  if p_amount is null or p_amount < 1 then raise exception 'Enter an amount of at least 1'; end if;
  if p_method not in ('easypaisa','jazzcash','bank') then raise exception 'Choose Easypaisa, JazzCash or Bank'; end if;
  if char_length(trim(coalesce(p_title, ''))) < 2 then raise exception 'Account holder name is required'; end if;
  if p_method in ('easypaisa','jazzcash') and v_num !~ '^03[0-9]{9}$' then
    raise exception 'Enter the 11 digit mobile account number (03XXXXXXXXX)';
  end if;
  if p_method = 'bank' then
    if char_length(trim(coalesce(p_bank, ''))) < 2 then raise exception 'Bank name is required'; end if;
    if v_num !~ '^[A-Za-z0-9]{8,34}$' then raise exception 'Enter a valid account number or IBAN'; end if;
  end if;
  if not move_money(auth.uid(), -round(p_amount, 2), 'withdraw',
        'Withdrawal to ' || p_method || ' ' || right(v_num, 4), v_id) then
    raise exception 'Not enough balance to withdraw this amount';
  end if;
  insert into withdrawals(id, user_id, amount, method, account_title, account_number, bank_name)
  values (v_id, auth.uid(), round(p_amount, 2), p_method, trim(p_title), v_num,
          case when p_method = 'bank' then trim(p_bank) else '' end);
  perform log_act(auth.uid(), 'withdrawal requested', v_id::text);
  return v_id;
end $$;

create or replace function admin_pay_withdrawal(p_id uuid, p_reference text) returns void
language plpgsql security definer set search_path = public as $$
declare w withdrawals;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  select * into w from withdrawals where id = p_id for update;
  if not found then raise exception 'Withdrawal not found'; end if;
  if w.status <> 'requested' then raise exception 'This withdrawal was already %', w.status; end if;
  update withdrawals set status = 'paid', admin_reference = trim(coalesce(p_reference, '')),
    handled_by = auth.uid(), handled_at = now() where id = p_id;
  perform notify(w.user_id, 'payment', 'Withdrawal sent', 'Rs ' || w.amount || ' was sent to your ' || w.method || ' account', null);
  perform log_act(auth.uid(), 'withdrawal paid', p_id::text);
end $$;

create or replace function admin_reject_withdrawal(p_id uuid, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare w withdrawals;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  if char_length(trim(coalesce(p_reason, ''))) < 3 then raise exception 'Please write a rejection reason'; end if;
  select * into w from withdrawals where id = p_id for update;
  if not found then raise exception 'Withdrawal not found'; end if;
  if w.status <> 'requested' then raise exception 'This withdrawal was already %', w.status; end if;
  update withdrawals set status = 'rejected', reject_reason = trim(p_reason),
    handled_by = auth.uid(), handled_at = now() where id = p_id;
  insert into wallet_ledger(user_id, amount, kind, note, reference)
  values (w.user_id, w.amount, 'refund', 'Withdrawal rejected: ' || trim(p_reason), 'REF-' || upper(left(w.id::text, 8)));
  perform notify(w.user_id, 'payment', 'Withdrawal rejected', 'Rs ' || w.amount || ' returned to your wallet. ' || trim(p_reason), null);
  perform log_act(auth.uid(), 'withdrawal rejected', p_id::text);
end $$;

-- 9. Payout: same flow as before, now with a payment reference and status.
--    A second call for the same listing returns the first payment (no second deduction).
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
  insert into payments(id, listing_id, seller_id, collector_id, amount, reference, status)
  values (v_id, l.id, l.seller_id, v_collector, l.total_amount, 'PAY-' || upper(left(v_id::text, 8)), 'paid');
  perform change_status(l.id, l.status, 'completed', l.seller_id, 'Payment released');
  perform notify(l.seller_id, 'payment', 'Payment received', 'Rs ' || l.total_amount || ' added to your wallet', l.id);
  perform notify(v_collector, 'payment', 'Payment sent', 'Rs ' || l.total_amount || ' paid for the pickup', l.id);
  return v_id;
end $$;

-- 10. Collector cannot submit a weighing worth more than the wallet balance:
--     the seller's approval would fail, so we stop it early with a clear message.
create or replace function submit_weights(p_listing uuid, p_weights jsonb) returns numeric
language plpgsql security definer set search_path = public as $$
declare l listings; v_collector uuid; w jsonb; v_total numeric; n_items int; v_bal numeric;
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
  select coalesce(sum(amount), 0) into v_bal from wallet_ledger where user_id = auth.uid();
  if v_bal < v_total then
    raise exception 'Wallet balance is Rs % but this pickup costs Rs %. Top up your wallet first.', v_bal, v_total;
  end if;
  update listings set total_amount = v_total where id = p_listing;
  perform change_status(p_listing, 'arrived', 'weighed', auth.uid(), 'Total Rs ' || v_total);
  perform notify(l.seller_id, 'weighed', 'Scrap weighed', 'Total Rs ' || v_total || '. Please approve the payment.', p_listing);
  return v_total;
end $$;

-- 11. Who may call what.
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
revoke execute on function move_money(uuid, numeric, text, text, uuid) from authenticated;
revoke execute on function do_payout(uuid) from authenticated;
revoke execute on function change_status(uuid, text, text, uuid, text) from authenticated;
revoke execute on function notify(uuid, text, text, text, uuid) from authenticated;
revoke execute on function log_act(uuid, text, text) from authenticated;
revoke execute on function ledger_reference() from authenticated;
revoke all on all tables in schema public from anon;
grant select on rates, current_rates to anon;

-- 12. Dispute fixes.
--     a) Cancelling a listing as admin also closes its open dispute.
--     b) Resolving a dispute whose listing is already cancelled / expired / completed just closes it
--        (before, it failed with "This listing has just changed" and the dispute stayed open forever).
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
    update disputes set status = 'resolved', outcome = 'cancel', resolution_note = 'Listing cancelled by admin',
      resolved_by = auth.uid(), resolved_at = now() where listing_id = p_listing and status = 'open';
    if v_collector is not null then
      perform notify(v_collector, 'cancelled', 'Pickup cancelled', 'This listing was cancelled', p_listing);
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

create or replace function resolve_dispute(p_dispute uuid, p_outcome text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare d disputes; v_status text;
begin
  if not is_admin() then raise exception 'Admin only'; end if;
  select * into d from disputes where id = p_dispute for update;
  if not found then raise exception 'Dispute not found'; end if;
  if d.status <> 'open' then raise exception 'This dispute is already resolved'; end if;
  select status into v_status from listings where id = d.listing_id for update;
  if v_status in ('cancelled','expired','completed') then
    update disputes set status = 'resolved', outcome = case when v_status = 'completed' then 'payout' else 'cancel' end,
      resolution_note = coalesce(nullif(trim(p_note), ''), 'Listing was already ' || v_status),
      resolved_by = auth.uid(), resolved_at = now() where id = d.id;
    perform notify(d.raised_by, 'dispute', 'Your dispute was closed', 'The listing was already ' || v_status, d.listing_id);
    return;
  end if;
  if p_outcome = 'payout' then
    perform do_payout(d.listing_id);
  elsif p_outcome = 'cancel' then
    perform change_status(d.listing_id, v_status, 'cancelled', auth.uid(), 'Cancelled by admin after dispute');
    update bids set status = 'rejected', updated_at = now() where listing_id = d.listing_id;
  else
    raise exception 'Outcome must be payout or cancel';
  end if;
  update disputes set status = 'resolved', outcome = p_outcome, resolution_note = coalesce(p_note, ''),
    resolved_by = auth.uid(), resolved_at = now() where id = d.id;
  perform notify(d.raised_by, 'dispute', 'Your dispute was resolved', 'Outcome: ' || p_outcome, d.listing_id);
end $$;

-- Repair disputes that were left open on an already settled listing.
update disputes set status = 'resolved',
  outcome = case when (select status from listings where id = disputes.listing_id) = 'completed' then 'payout' else 'cancel' end,
  resolution_note = 'Listing was already settled', resolved_at = now()
where status = 'open' and listing_id in (select id from listings where status in ('cancelled','expired','completed'));

revoke execute on function set_status(uuid, text, text) from public, anon;
revoke execute on function resolve_dispute(uuid, text, text) from public, anon;
grant execute on function set_status(uuid, text, text) to authenticated;
grant execute on function resolve_dispute(uuid, text, text) to authenticated;

-- 13. Live updates: tell Supabase Realtime to send changes of these tables to the app.
--     (Row Level Security still decides which rows each user receives.)
do $$
declare t text;
begin
  foreach t in array array['listings','listing_items','listing_photos','listing_events','bids','bid_items','messages',
    'wallet_ledger','payments','disputes','ratings','schedules','notifications','topup_requests','withdrawals','profiles','rates']
  loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- 14. Materials list in the database, so the admin can add new scrap types (for example a TV)
--     with a picture and a rate, and sellers can pick "Other" and type what it is.
create table if not exists materials (
  key text primary key check (key ~ '^[a-z0-9_]{2,30}$'),
  name text not null check (char_length(name) between 2 and 40),
  image_url text,                     -- picture uploaded by the admin (null = built-in picture)
  created_by uuid references profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
insert into materials(key, name) values
  ('paper','Paper'),('books','Books'),('cardboard','Cardboard'),('plastic','Plastic'),
  ('iron','Iron'),('aluminium','Aluminium'),('copper','Copper'),('ewaste','E-waste'),('other','Other')
on conflict (key) do nothing;

-- the fixed lists are replaced by a link to the materials table
do $$
declare c record;
begin
  for c in select conrelid::regclass::text tbl, conname from pg_constraint
           where contype = 'c' and conrelid in ('public.rates'::regclass, 'public.listing_items'::regclass)
             and pg_get_constraintdef(oid) like '%ewaste%'
  loop
    execute format('alter table %s drop constraint %I', c.tbl, c.conname);
  end loop;
end $$;
alter table rates drop constraint if exists rates_material_fk;
alter table rates add constraint rates_material_fk foreign key (material) references materials(key);
alter table listing_items drop constraint if exists listing_items_material_fk;
alter table listing_items add constraint listing_items_material_fk foreign key (material) references materials(key);
-- "Other" needs a short description of what it is
alter table listing_items drop constraint if exists listing_items_other_label;
alter table listing_items add constraint listing_items_other_label check (material <> 'other' or char_length(trim(label)) >= 2);

alter table materials enable row level security;
drop policy if exists materials_select on materials;
create policy materials_select on materials for select to anon, authenticated using (true);
drop policy if exists materials_insert on materials;
create policy materials_insert on materials for insert to authenticated with check (is_admin());
drop policy if exists materials_update on materials;
create policy materials_update on materials for update to authenticated using (is_admin()) with check (is_admin());
grant select on materials to anon, authenticated;
grant insert, update on materials to authenticated;

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'materials') then
    alter publication supabase_realtime add table public.materials;
  end if;
end $$;
