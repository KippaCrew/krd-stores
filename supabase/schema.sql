-- =====================================================================
--  KIPPA CREW (Kippa Ring Depot)  —  Supabase database
--  Run this whole file once in Supabase > SQL Editor > New query > Run.
--  It is safe to run again (it updates functions and keeps your data).
-- =====================================================================
--
--  Security model
--  --------------
--  * Every table has Row Level Security ON with NO policies, so the public
--    "anon" key cannot read or write any table directly.
--  * The app only talks to the database through the functions below
--    (SECURITY DEFINER). Each one checks a session token issued by
--    login() after a correct name + PIN, and admin-only functions also
--    check the role.
--  * The one exception is tracks_inbound(), which TRACKS calls. It needs
--    the secret link key from Settings > TRACKS link, and can only add or
--    cancel uniform collection tickets.
--  * PINs are stored as bcrypt hashes. 3 wrong PINs in a row locks that
--    person until a Manager (or Administrator, for crew) resets their PIN.
--  * Sign-ins expire after a few days unused (see krd_private.session_days),
--    and anyone can sign out of every device from Me.
--  * Internal helpers live in the "krd_private" schema, which the API
--    cannot see.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- Email (pg_net) and the daily schedule (pg_cron). On Supabase both are
-- available; if either fails to enable, the app still works without it.
do $$ begin
  begin create extension if not exists pg_net;  exception when others then raise notice 'pg_net not enabled: %', sqlerrm; end;
  begin create extension if not exists pg_cron; exception when others then raise notice 'pg_cron not enabled: %', sqlerrm; end;
end $$;

create schema if not exists krd_private;
revoke all on schema krd_private from public;
do $$ begin
  execute 'revoke all on schema krd_private from anon, authenticated';
exception when undefined_object then null; end $$;

-- ---------------------------------------------------------------------
--  TABLES
-- ---------------------------------------------------------------------
create table if not exists public.staff (
  id              uuid primary key default gen_random_uuid(),
  name            text not null,
  pin_hash        text not null,
  role            text not null default 'staff' check (role in ('staff','admin')),
  active          boolean not null default true,
  failed_attempts int not null default 0,
  locked_until    timestamptz,
  last_login      timestamptz,
  created_at      timestamptz not null default now()
);
create unique index if not exists staff_name_uq on public.staff (lower(name));
alter table public.staff add column if not exists can_broadcast boolean not null default false;
-- Roles: 'staff', 'administrator' (depot admin), 'admin' (= Manager in the app)
alter table public.staff drop constraint if exists staff_role_check;
alter table public.staff add constraint staff_role_check check (role in ('staff','administrator','admin'));
alter table public.staff add column if not exists must_change_pin boolean not null default false;
alter table public.staff add column if not exists position text not null default 'other';
-- Union affiliation was removed from the app: tidy it away on older databases
alter table public.staff drop constraint if exists staff_union_chk;
alter table public.staff drop column if exists union_affiliation;
-- When this person last looked at the bulletin board (drives the "new" badge)
alter table public.staff add column if not exists board_seen timestamptz not null default now();
do $$ begin
  alter table public.staff add constraint staff_position_chk check (position in ('driver','guard','other'));
exception when duplicate_object then null; end $$;

create table if not exists public.sessions (
  token      uuid primary key default gen_random_uuid(),
  staff_id   uuid not null references public.staff(id) on delete cascade,
  created_at timestamptz not null default now(),
  last_seen  timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days'
);
create index if not exists sessions_staff_idx on public.sessions(staff_id);

create table if not exists public.items (
  id            uuid primary key default gen_random_uuid(),
  name          text not null,
  category      text not null default 'General',
  unit          text not null default 'each',
  code          text,                       -- optional: your TRACKS / supplier code
  on_hand       int  not null default 0,
  par           int  not null default 0,    -- reorder when on hand is AT or BELOW this
  order_up_to   int,                        -- suggested order brings stock up to this
  max_per_take  int,                        -- optional limit per take (null = no limit)
  active        boolean not null default true,
  below_par_alerted boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create unique index if not exists items_name_uq on public.items (lower(name)) where active;

-- Phones that have turned on notifications (one row per phone/browser)
create table if not exists public.push_subscriptions (
  id         bigserial primary key,
  staff_id   uuid not null references public.staff(id) on delete cascade,
  endpoint   text not null unique,
  p256dh     text not null,
  auth       text not null,
  device     text,
  created_at timestamptz not null default now()
);
create index if not exists push_subs_staff_idx on public.push_subscriptions(staff_id);
alter table public.push_subscriptions enable row level security;
revoke all on public.push_subscriptions from public;
do $$ begin execute 'revoke all on public.push_subscriptions from anon, authenticated';
exception when undefined_object then null; end $$;

-- One photo per item (resized on the phone before upload)
create table if not exists public.item_images (
  item_id    uuid primary key references public.items(id) on delete cascade,
  mime       text not null,
  data       bytea not null,
  ver        bigint not null,
  updated_at timestamptz not null default now()
);
alter table public.item_images enable row level security;
revoke all on public.item_images from public;
do $$ begin execute 'revoke all on public.item_images from anon, authenticated';
exception when undefined_object then null; end $$;

create table if not exists public.stocktakes (
  id           uuid primary key default gen_random_uuid(),
  status       text not null default 'open' check (status in ('open','completed','cancelled')),
  note         text,
  started_by   uuid references public.staff(id),
  started_at   timestamptz not null default now(),
  completed_by uuid references public.staff(id),
  completed_at timestamptz
);
create unique index if not exists one_open_stocktake on public.stocktakes ((status)) where status = 'open';

create table if not exists public.stocktake_counts (
  stocktake_id      uuid not null references public.stocktakes(id) on delete cascade,
  item_id           uuid not null references public.items(id),
  counted           int  not null check (counted >= 0),
  expected_at_count int  not null,     -- system qty at the moment of counting (never shown while counting)
  counted_by        uuid references public.staff(id),
  counted_at        timestamptz not null default now(),
  primary key (stocktake_id, item_id)
);

create table if not exists public.transactions (
  id           bigserial primary key,
  item_id      uuid not null references public.items(id),
  staff_id     uuid references public.staff(id),
  kind         text not null check (kind in ('take','receive','adjust','stocktake','undo')),
  qty          int  not null,          -- signed change to on hand (take = negative)
  note         text,
  stocktake_id uuid references public.stocktakes(id),
  undone       boolean not null default false,
  exported_at  timestamptz,            -- set when you mark it as entered into TRACKS
  created_at   timestamptz not null default now()
);
create index if not exists tx_created_idx on public.transactions(created_at desc);
create index if not exists tx_item_idx on public.transactions(item_id);
create index if not exists tx_staff_idx on public.transactions(staff_id);

-- (Chat was replaced by the bulletin board. The chat tables and functions are removed in
--  the "REMOVED FEATURES" section below, so older databases are tidied up when this runs.)

create table if not exists public.settings (
  key   text primary key,
  value text
);
insert into public.settings(key, value) values
  ('alert_email', ''),
  ('resend_api_key', ''),
  ('email_from', 'Kippa Crew <onboarding@resend.dev>'),
  ('instant_alerts', 'true'),
  ('daily_summary', 'true'),
  ('app_url', ''),
  ('default_pin', '0000'),
  ('push_url', ''), ('push_secret', ''), ('vapid_public', ''), ('vapid_private', '')
on conflict (key) do nothing;
update public.settings set value = 'Kippa Crew <onboarding@resend.dev>'
 where key = 'email_from' and value = 'Kippa Ring Depot Stores <onboarding@resend.dev>';

-- The notification sender (Edge Function) reads these with the server-only key
do $$ begin
  execute 'grant select, insert, update, delete on public.settings, public.push_subscriptions to service_role';
exception when undefined_object then null; end $$;


create table if not exists public.email_log (
  id         bigserial primary key,
  request_id bigint,
  subject    text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
--  REMOVED FEATURES (safe to re-run)
--  Chat, group chats and union affiliation were replaced by the bulletin board.
--  On a database that still has them, this deletes the old chat messages and groups.
-- ---------------------------------------------------------------------
drop table if exists public.message_reads cascade;
drop table if exists public.messages cascade;
drop table if exists public.chat_group_members cascade;
drop table if exists public.chat_groups cascade;
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig
             from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where (n.nspname = 'public' and p.proname = any(array['unread_total_for','list_conversations','get_messages','send_message',
                                                                  'chat_people','create_group','group_info','update_group','leave_group','delete_group']))
               or (n.nspname = 'krd_private' and p.proname = any(array['in_group','group_members','can_chat','check_convo']))
  loop
    execute format('drop function if exists %s cascade', f.sig);
  end loop;
end $$;

-- Lock every table down: no direct access with the public key.
do $$
declare t text;
begin
  foreach t in array array['staff','sessions','items','stocktakes','stocktake_counts',
                           'transactions','settings','email_log']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public', t);
    begin
      execute format('revoke all on public.%I from anon, authenticated', t);
    exception when undefined_object then null; end;
  end loop;
end $$;

-- ---------------------------------------------------------------------
--  PRIVATE HELPERS (not callable from the app)
-- ---------------------------------------------------------------------
create or replace function krd_private.err(msg text) returns void
language plpgsql as $$ begin raise exception using message = msg, errcode = 'P0001'; end $$;

-- How many days a sign-in lasts without being used (it renews each time the app is used).
-- Crew: 30 days. Managers and Administrators: 7 days. Change the numbers here to suit.
create or replace function krd_private.session_days(p_role text) returns int
language sql immutable as $$ select case when p_role in ('admin','administrator') then 7 else 30 end $$;

-- Validates a session token; returns the staff row. Raises SESSION_EXPIRED / ADMIN_ONLY.
create or replace function krd_private.auth(p_token uuid, p_admin boolean default false)
returns public.staff
language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff;
begin
  select st.* into s
    from public.sessions se join public.staff st on st.id = se.staff_id
   where se.token = p_token and se.expires_at > now() and st.active;
  if not found then perform krd_private.err('SESSION_EXPIRED'); end if;
  if s.must_change_pin then perform krd_private.err('PIN_CHANGE_REQUIRED'); end if;
  if p_admin and s.role <> 'admin' then perform krd_private.err('ADMIN_ONLY'); end if;
  update public.sessions set last_seen = now(), expires_at = now() + make_interval(days => krd_private.session_days(s.role))
   where token = p_token and last_seen < now() - interval '1 hour';
  return s;
end $$;

-- Managers or Administrators
create or replace function krd_private.auth_office(p_token uuid)
returns public.staff
language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  if s.role not in ('admin','administrator') then perform krd_private.err('ADMIN_ONLY'); end if;
  return s;
end $$;

create or replace function krd_private.me_json(s public.staff) returns jsonb
language sql immutable as $$
  select jsonb_build_object('id', s.id, 'name', s.name, 'role', s.role,
                            'can_broadcast', (s.role in ('admin','administrator') or s.can_broadcast),
                            'broadcast_kind', case when s.role = 'administrator' then 'depot' else 'toi' end,
                            'must_change_pin', s.must_change_pin, 'position', s.position)
$$;

create or replace function krd_private.setting(p_key text) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select value from public.settings where key = p_key), '')
$$;

create or replace function krd_private.html_escape(t text) returns text
language sql immutable as $$
  select replace(replace(replace(coalesce(t,''), '&', '&amp;'), '<', '&lt;'), '>', '&gt;')
$$;

-- Sends an email through Resend (https://resend.com) using pg_net.
-- Never raises: a failed email must never block a stock transaction.
create or replace function krd_private.send_email(p_subject text, p_html text)
returns bigint
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_key text := krd_private.setting('resend_api_key');
  v_to  text := krd_private.setting('alert_email');
  v_from text := coalesce(nullif(krd_private.setting('email_from'), ''), 'Kippa Crew <onboarding@resend.dev>');
  v_req bigint;
begin
  if v_key = '' or v_to = '' then return null; end if;
  begin
    execute 'select net.http_post(url := $1, body := $2, headers := $3)'
      into v_req
      using 'https://api.resend.com/emails',
            jsonb_build_object('from', v_from,
                               'to', (select jsonb_agg(trim(x)) from unnest(string_to_array(v_to, ',')) x where trim(x) <> ''),
                               'subject', p_subject, 'html', p_html),
            jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key);
    insert into public.email_log(request_id, subject) values (v_req, p_subject);
  exception when others then
    insert into public.email_log(request_id, subject) values (null, 'FAILED: ' || p_subject || ' — ' || sqlerrm);
  end;
  return v_req;
end $$;

-- Sends a phone notification to these people (only those who turned notifications on).
-- Never raises: a failed notification must never block anything else.
create or replace function krd_private.push(p_recipients uuid[], p_title text, p_body text, p_url text, p_tag text, p_urgent boolean default false)
returns void
language plpgsql security definer set search_path = public, extensions as $$
declare v_url text := krd_private.setting('push_url'); v_secret text := krd_private.setting('push_secret'); v_ids uuid[];
begin
  if v_url = '' or v_secret = '' or p_recipients is null then return; end if;
  select array_agg(distinct ps.staff_id) into v_ids
    from public.push_subscriptions ps join public.staff st on st.id = ps.staff_id
   where ps.staff_id = any(p_recipients) and st.active;
  if v_ids is null then return; end if;
  begin
    execute 'select net.http_post(url := $1, body := $2, headers := $3)'
      using v_url,
            jsonb_build_object('action', 'send', 'secret', v_secret, 'recipients', to_jsonb(v_ids),
                               'title', left(coalesce(p_title, 'Kippa Crew'), 80), 'body', left(coalesce(p_body, ''), 240),
                               'url', coalesce(p_url, '#/'), 'tag', coalesce(p_tag, 'kippa'), 'urgent', coalesce(p_urgent, false)),
            jsonb_build_object('Content-Type', 'application/json');
  exception when others then null;
  end;
end $$;

create or replace function krd_private.suggest_order(i public.items) returns int
language sql immutable as $$
  select greatest(coalesce(i.order_up_to, i.par * 2) - i.on_hand, 1)
$$;

-- Call after any stock change. Flags items that just dropped to/below par
-- and sends ONE email listing them; clears the flag once stock is back above par.
create or replace function krd_private.refresh_alerts()
returns void
language plpgsql security definer set search_path = public as $$
declare v_rows text; v_n int; v_url text := krd_private.setting('app_url'); v_push text;
begin
  update public.items set below_par_alerted = false
   where below_par_alerted and (on_hand > par or not active or par <= 0);

  with newly as (
    update public.items set below_par_alerted = true
     where active and par > 0 and on_hand <= par and not below_par_alerted
    returning *
  )
  select count(*),
         string_agg(format('<tr><td style="padding:6px 10px;border-bottom:1px solid #eee">%s</td>'
                           '<td style="padding:6px 10px;border-bottom:1px solid #eee;text-align:right;color:#b42318"><b>%s</b></td>'
                           '<td style="padding:6px 10px;border-bottom:1px solid #eee;text-align:right">%s</td>'
                           '<td style="padding:6px 10px;border-bottom:1px solid #eee;text-align:right"><b>%s %s</b></td></tr>',
                           krd_private.html_escape(n.name), n.on_hand, n.par,
                           krd_private.suggest_order(n), krd_private.html_escape(n.unit)), '' order by n.name),
         string_agg(format('%s (%s left, par %s)', n.name, n.on_hand, n.par), ', ' order by n.name)
    into v_n, v_rows, v_push
    from newly n;

  -- phone notification to managers
  if v_n > 0 then
    perform krd_private.push((select array_agg(id) from public.staff where active and role = 'admin'),
                             '📦 Reorder needed', v_push, '#/stock?low', 'low-stock');
  end if;

  if v_n > 0 and krd_private.setting('instant_alerts') = 'true' then
    perform krd_private.send_email(
      format('Reorder needed: %s item%s at or below par', v_n, case when v_n = 1 then '' else 's' end),
      '<div style="font-family:Arial,sans-serif;max-width:560px">'
      || '<h2 style="color:#00768C;margin:0 0 4px">Kippa Crew</h2>'
      || '<p style="margin:0 0 14px;color:#555">These items just reached their par level:</p>'
      || '<table style="border-collapse:collapse;width:100%;font-size:14px">'
      || '<tr style="background:#f3f6f4"><th style="padding:6px 10px;text-align:left">Item</th><th style="padding:6px 10px;text-align:right">On hand</th><th style="padding:6px 10px;text-align:right">Par</th><th style="padding:6px 10px;text-align:right">Suggested order</th></tr>'
      || v_rows || '</table>'
      || case when v_url <> '' then format('<p style="margin-top:16px"><a href="%s" style="background:#00768C;color:#fff;padding:10px 16px;border-radius:8px;text-decoration:none">Open the app</a></p>', v_url) else '' end
      || '</div>');
  end if;
end $$;

create or replace function krd_private.item_json(i public.items, p_admin boolean)
returns jsonb language sql stable security definer set search_path = public as $$
  select case when p_admin then
    jsonb_build_object('id', i.id, 'name', i.name, 'category', i.category, 'unit', i.unit, 'code', i.code,
                       'on_hand', i.on_hand, 'par', i.par, 'order_up_to', i.order_up_to,
                       'max_per_take', i.max_per_take, 'active', i.active,
                       'low', (i.par > 0 and i.on_hand <= i.par), 'suggest', krd_private.suggest_order(i),
                       'img', (select ver from public.item_images where item_id = i.id))
  else
    jsonb_build_object('id', i.id, 'name', i.name, 'category', i.category, 'unit', i.unit,
                       'max_per_take', i.max_per_take, 'img', (select ver from public.item_images where item_id = i.id))
  end
$$;

-- ---------------------------------------------------------------------
--  PUBLIC API — SIGN IN
-- ---------------------------------------------------------------------

-- Is this a brand new install (no staff yet)?
create or replace function public.app_status()
returns jsonb language sql security definer set search_path = public as $$
  select jsonb_build_object('needs_setup', not exists(select 1 from public.staff), 'version', 1)
$$;

-- One-time: create the first admin. Only works while there are no staff at all.
create or replace function public.setup_first_admin(p_name text, p_pin text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid; v_token uuid;
begin
  perform pg_advisory_xact_lock(42);
  if exists(select 1 from public.staff) then perform krd_private.err('Setup has already been done.'); end if;
  if coalesce(trim(p_name),'') = '' then perform krd_private.err('Please enter your name.'); end if;
  if p_pin !~ '^[0-9]{4,8}$' then perform krd_private.err('PIN must be 4 to 8 digits.'); end if;
  insert into public.staff(name, pin_hash, role) values (trim(p_name), crypt(p_pin, gen_salt('bf', 8)), 'admin')
  returning id into v_id;
  insert into public.sessions(staff_id) values (v_id) returning token into v_token;
  return jsonb_build_object('token', v_token, 'me', (select krd_private.me_json(st) from public.staff st where st.id = v_id));
end $$;

-- Names shown on the sign-in screen.
create or replace function public.list_people()
returns jsonb language sql security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'name', name) order by lower(name)), '[]'::jsonb)
    from public.staff where active
$$;

create or replace function public.login(p_staff_id uuid, p_pin text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff; v_token uuid; v_left int;
begin
  select * into s from public.staff where id = p_staff_id and active for update;
  if not found then perform krd_private.err('Unknown person.'); end if;
  -- locked after 3 wrong PINs: stays locked until someone resets the PIN
  if s.locked_until is not null and s.locked_until > now() then
    perform krd_private.err(case when s.role = 'admin'
      then 'LOCKED: Too many wrong PINs. Another Manager needs to reset your PIN.'
      else 'LOCKED: Too many wrong PINs. Ask your manager to reset your PIN.' end);
  end if;
  if s.pin_hash <> crypt(coalesce(p_pin,''), s.pin_hash) then
    update public.staff set failed_attempts = failed_attempts + 1,
           locked_until = case when failed_attempts + 1 >= 3 then 'infinity'::timestamptz else null end
     where id = s.id;
    v_left := 3 - (s.failed_attempts + 1);
    -- commit the failed attempt even though we report an error
    return jsonb_build_object('error', case when v_left <= 0
                                       then 'LOCKED: That was the 3rd wrong PIN. Your account is locked until your manager resets your PIN.'
                                       when v_left = 1 then 'Wrong PIN. You have 1 try left before your account is locked.'
                                       else 'Wrong PIN. You have ' || v_left || ' tries left before your account is locked.' end,
                              'locked', v_left <= 0, 'left', greatest(v_left, 0));
  end if;
  update public.staff set failed_attempts = 0, locked_until = null, last_login = now() where id = s.id;
  delete from public.sessions where expires_at < now();
  insert into public.sessions(staff_id, expires_at) values (s.id, now() + make_interval(days => krd_private.session_days(s.role))) returning token into v_token;
  return jsonb_build_object('token', v_token, 'me', krd_private.me_json(s));
end $$;

create or replace function public.logout(p_token uuid)
returns void language sql security definer set search_path = public as $$
  delete from public.sessions where token = p_token
$$;

-- Sign out of every phone and computer (this one too). Notification subscriptions on those devices are dropped as well.
create or replace function public.logout_all(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_n int;
begin
  delete from public.sessions where staff_id = s.id;
  get diagnostics v_n = row_count;
  delete from public.push_subscriptions where staff_id = s.id;
  return jsonb_build_object('devices', v_n);
end $$;

-- A Manager/Administrator signs someone else out everywhere (lost phone, someone left a shared device signed in)
create or replace function public.signout_person(p_token uuid, p_staff_id uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); v_role text; v_name text; v_n int;
begin
  select role, name into v_role, v_name from public.staff where id = p_staff_id;
  if v_name is null then perform krd_private.err('Person not found.'); end if;
  if s.role = 'administrator' and v_role = 'admin' then perform krd_private.err('Only a Manager can sign a Manager out.'); end if;
  if p_staff_id = s.id then perform krd_private.err('To sign yourself out of other devices, use Me → Sign out of all devices.'); end if;
  delete from public.sessions where staff_id = p_staff_id;
  get diagnostics v_n = row_count;
  delete from public.push_subscriptions where staff_id = p_staff_id;
  return jsonb_build_object('name', v_name, 'devices', v_n);
end $$;

create or replace function public.me(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff;
begin
  select st.* into s from public.sessions se join public.staff st on st.id = se.staff_id
   where se.token = p_token and se.expires_at > now() and st.active;
  if not found then perform krd_private.err('SESSION_EXPIRED'); end if;
  return krd_private.me_json(s);
end $$;

-- Default PIN (shown on the Staff screen to Managers and Administrators)
create or replace function public.staff_default_pin(p_token uuid)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  return coalesce(nullif(krd_private.setting('default_pin'), ''), '0000');
end $$;

-- First sign-in (or after a reset): the person chooses their own PIN.
create or replace function public.set_own_pin(p_token uuid, p_new text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff;
begin
  select st.* into s from public.sessions se join public.staff st on st.id = se.staff_id
   where se.token = p_token and se.expires_at > now() and st.active for update of st;
  if not found then perform krd_private.err('SESSION_EXPIRED'); end if;
  if not s.must_change_pin then perform krd_private.err('Use Me → Change my PIN instead.'); end if;
  if coalesce(p_new,'') !~ '^[0-9]{4}$' then perform krd_private.err('PIN must be 4 digits.'); end if;
  if s.pin_hash = crypt(p_new, s.pin_hash) then perform krd_private.err('Choose a PIN that is different from your temporary PIN.'); end if;
  if p_new in ('0000','1111','2222','3333','4444','5555','6666','7777','8888','9999','1234','4321')
     or p_new = krd_private.setting('default_pin') then
    perform krd_private.err('That PIN is too easy to guess. Please choose another.');
  end if;
  update public.staff set pin_hash = crypt(p_new, gen_salt('bf', 8)), must_change_pin = false where id = s.id
  returning * into s;
  return krd_private.me_json(s);
end $$;

-- Manager: reset someone's PIN to the default PIN. They choose a new one at next sign-in.
create or replace function public.reset_pin(p_token uuid, p_staff_id uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); v_pin text := krd_private.setting('default_pin'); v_name text;
begin
  if p_staff_id = s.id then perform krd_private.err('To change your own PIN, use Me → Change my PIN.'); end if;
  if s.role = 'administrator' and (select role from public.staff where id = p_staff_id) = 'admin' then
    perform krd_private.err('Only a Manager can reset a Manager''s PIN.');
  end if;
  if v_pin !~ '^[0-9]{4}$' then v_pin := '0000'; end if;
  update public.staff set pin_hash = crypt(v_pin, gen_salt('bf', 8)), must_change_pin = true,
         failed_attempts = 0, locked_until = null
   where id = p_staff_id returning name into v_name;
  if v_name is null then perform krd_private.err('Person not found.'); end if;
  delete from public.sessions where staff_id = p_staff_id;
  return jsonb_build_object('name', v_name, 'pin', v_pin);
end $$;

-- Light poll the app makes every ~20s: new board posts, broadcasts + low stock count.
create or replace function public.heartbeat(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return jsonb_build_object(
    'board_new', krd_private.board_new_for(s),
    'low', case when s.role = 'admin' then (select count(*) from public.items where active and par > 0 and on_hand <= par) else 0 end,
    'broadcasts', krd_private.unseen_broadcasts(s.id),
    'urgent', krd_private.urgent_broadcasts(s.id),
    'uniforms_ready', (select count(*) from public.uniform_orders where staff_id = s.id and status = 'arrived'),
    'toi', krd_private.toi_now(),
    'suggestions_new', case when s.role = 'admin' then (select count(*) from public.suggestions where status = 'new') else 0 end,
    'uniforms_open', case when s.role in ('admin','administrator') then (select count(*) from public.uniform_orders where status in ('in_transit','arrived')) else 0 end,
    'whats_new', (select count(*) from public.release_notes n where not n.deleted and n.published_at >= s.created_at
                   and not exists(select 1 from public.release_note_acks a where a.note_id = n.id and a.staff_id = s.id)));
end $$;

drop function if exists public.change_my_pin(uuid, text, text);
create or replace function public.change_my_pin(p_token uuid, p_old text, p_new text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_left int;
begin
  if s.pin_hash <> crypt(coalesce(p_old,''), s.pin_hash) then
    -- guessing the current PIN counts towards the same 3-strike lock as signing in
    update public.staff set failed_attempts = failed_attempts + 1,
           locked_until = case when failed_attempts + 1 >= 3 then 'infinity'::timestamptz else null end
     where id = s.id;
    v_left := 3 - (s.failed_attempts + 1);
    if v_left <= 0 then delete from public.sessions where staff_id = s.id; end if;
    return jsonb_build_object('error', case when v_left <= 0 then 'LOCKED: That was the 3rd wrong PIN. Your account is locked until your manager resets your PIN.'
                                            else 'Current PIN is wrong. You have ' || v_left || ' ' || case when v_left = 1 then 'try' else 'tries' end || ' left before your account is locked.' end,
                              'locked', v_left <= 0);
  end if;
  if p_new !~ '^[0-9]{4,8}$' then perform krd_private.err('PIN must be 4 to 8 digits.'); end if;
  update public.staff set pin_hash = crypt(p_new, gen_salt('bf', 8)), failed_attempts = 0 where id = s.id;
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------
--  ITEMS & TAKING STOCK (everyone)
-- ---------------------------------------------------------------------
create or replace function public.list_items(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(krd_private.item_json(i, s.role = 'admin') order by lower(i.category), lower(i.name))
                     from public.items i where i.active), '[]'::jsonb);
end $$;

-- p_lines: [{"item_id": "...", "qty": 2}, ...]
create or replace function public.take_items(p_token uuid, p_lines jsonb, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); l jsonb; v_qty int; i public.items; v_n int := 0;
begin
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then perform krd_private.err('Nothing selected.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    v_qty := (l->>'qty')::int;
    if v_qty is null or v_qty < 1 or v_qty > 999 then perform krd_private.err('Quantity must be between 1 and 999.'); end if;
    select * into i from public.items where id = (l->>'item_id')::uuid and active for update;
    if not found then perform krd_private.err('An item is no longer available. Refresh and try again.'); end if;
    if i.max_per_take is not null and v_qty > i.max_per_take then
      perform krd_private.err(format('%s: max %s per take. Ask the manager if you need more.', i.name, i.max_per_take));
    end if;
    update public.items set on_hand = on_hand - v_qty, updated_at = now() where id = i.id;
    insert into public.transactions(item_id, staff_id, kind, qty, note)
    values (i.id, s.id, 'take', -v_qty, nullif(trim(coalesce(p_note,'')), ''));
    v_n := v_n + v_qty;
  end loop;
  perform krd_private.refresh_alerts();
  return jsonb_build_object('ok', true, 'units', v_n);
end $$;

create or replace function public.my_history(p_token uuid, p_limit int default 50)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(x order by x.id desc) from (
    select t.id, t.kind, -t.qty as qty, t.note, t.created_at, t.undone, it.name as item, it.unit,
           (t.kind = 'take' and not t.undone and t.exported_at is null and t.created_at > now() - interval '15 minutes') as can_undo
      from public.transactions t join public.items it on it.id = t.item_id
     where t.staff_id = s.id and t.kind = 'take'
     order by t.id desc limit least(greatest(p_limit, 1), 200)) x), '[]'::jsonb);
end $$;

-- Staff can undo their own take within 15 minutes (fixes mis-taps).
create or replace function public.undo_take(p_token uuid, p_tx_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); t public.transactions;
begin
  select * into t from public.transactions where id = p_tx_id for update;
  if not found or t.kind <> 'take' or t.undone then perform krd_private.err('That entry cannot be undone.'); end if;
  if t.staff_id <> s.id and s.role <> 'admin' then perform krd_private.err('You can only undo your own entries.'); end if;
  if s.role <> 'admin' and t.created_at < now() - interval '15 minutes' then
    perform krd_private.err('Too late to undo (15 min). Ask the manager.');
  end if;
  if t.exported_at is not null then perform krd_private.err('Already entered into TRACKS — ask the manager to adjust.'); end if;
  update public.transactions set undone = true where id = t.id;
  update public.items set on_hand = on_hand - t.qty, updated_at = now() where id = t.item_id;
  insert into public.transactions(item_id, staff_id, kind, qty, note)
  values (t.item_id, s.id, 'undo', -t.qty, 'Undo of entry #' || t.id);
  perform krd_private.refresh_alerts();
end $$;

-- ---------------------------------------------------------------------
--  ADMIN — ITEMS, RECEIVING, ADJUSTMENTS
-- ---------------------------------------------------------------------
create or replace function public.admin_dashboard(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return jsonb_build_object(
    'low', coalesce((select jsonb_agg(krd_private.item_json(i, true) order by (i.on_hand::numeric / nullif(i.par,0)), lower(i.name))
                       from public.items i where i.active and i.par > 0 and i.on_hand <= i.par), '[]'::jsonb),
    'recent', coalesce((select jsonb_agg(x order by x.id desc) from (
        select t.id, t.kind, t.qty, t.note, t.created_at, t.undone, it.name as item, it.unit, st.name as who
          from public.transactions t join public.items it on it.id = t.item_id left join public.staff st on st.id = t.staff_id
         order by t.id desc limit 40) x), '[]'::jsonb),
    'today_takes', (select coalesce(sum(-qty),0) from public.transactions
                     where kind = 'take' and not undone
                       and created_at >= date_trunc('day', now() at time zone 'Australia/Brisbane') at time zone 'Australia/Brisbane'),
    'unexported', (select count(*) from public.transactions where kind = 'take' and not undone and exported_at is null),
    'uniforms_open', (select count(*) from public.uniform_orders where status in ('in_transit','arrived')),
    'suggestions_new', (select count(*) from public.suggestions where status = 'new'),
    'item_count', (select count(*) from public.items where active),
    'staff_count', (select count(*) from public.staff where active),
    'open_stocktake', (select id from public.stocktakes where status = 'open'));
end $$;

-- Create or update one item. If on_hand is changed, an 'adjust' entry is recorded.
create or replace function public.save_item(p_token uuid, p_item jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); i public.items; v_id uuid; v_new_on_hand int;
begin
  if coalesce(trim(p_item->>'name'),'') = '' then perform krd_private.err('Item name is required.'); end if;
  v_id := nullif(p_item->>'id','')::uuid;
  if v_id is null then
    insert into public.items(name, category, unit, code, on_hand, par, order_up_to, max_per_take)
    values (trim(p_item->>'name'),
            coalesce(nullif(trim(p_item->>'category'),''), 'General'),
            coalesce(nullif(trim(p_item->>'unit'),''), 'each'),
            nullif(trim(p_item->>'code'),''),
            coalesce((p_item->>'on_hand')::int, 0),
            greatest(coalesce((p_item->>'par')::int, 0), 0),
            nullif(p_item->>'order_up_to','')::int,
            nullif(p_item->>'max_per_take','')::int)
    returning * into i;
    if i.on_hand <> 0 then
      insert into public.transactions(item_id, staff_id, kind, qty, note) values (i.id, s.id, 'adjust', i.on_hand, 'Opening stock');
    end if;
  else
    select * into i from public.items where id = v_id for update;
    if not found then perform krd_private.err('Item not found.'); end if;
    v_new_on_hand := coalesce((p_item->>'on_hand')::int, i.on_hand);
    if v_new_on_hand <> i.on_hand then
      insert into public.transactions(item_id, staff_id, kind, qty, note)
      values (i.id, s.id, 'adjust', v_new_on_hand - i.on_hand, coalesce(nullif(trim(p_item->>'adjust_note'),''), 'Manual adjustment'));
    end if;
    update public.items set
      name = trim(p_item->>'name'),
      category = coalesce(nullif(trim(p_item->>'category'),''), 'General'),
      unit = coalesce(nullif(trim(p_item->>'unit'),''), 'each'),
      code = nullif(trim(p_item->>'code'),''),
      on_hand = v_new_on_hand,
      par = greatest(coalesce((p_item->>'par')::int, par), 0),
      order_up_to = nullif(p_item->>'order_up_to','')::int,
      max_per_take = nullif(p_item->>'max_per_take','')::int,
      updated_at = now()
    where id = i.id returning * into i;
  end if;
  perform krd_private.refresh_alerts();
  return krd_private.item_json(i, true);
exception when unique_violation then
  perform krd_private.err('An item with that name already exists.');
end $$;

create or replace function public.archive_item(p_token uuid, p_item_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.items set active = false, updated_at = now() where id = p_item_id;
  perform krd_private.refresh_alerts();
end $$;

-- Bulk import / update by name. p_rows: [{name, category, unit, code, on_hand, par, order_up_to, max_per_take}]
create or replace function public.import_items(p_token uuid, p_rows jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); r jsonb; v_existing uuid; v_added int := 0; v_updated int := 0;
begin
  for r in select * from jsonb_array_elements(p_rows) loop
    continue when coalesce(trim(r->>'name'),'') = '';
    select id into v_existing from public.items where lower(name) = lower(trim(r->>'name')) and active;
    if v_existing is null then
      perform public.save_item(p_token, r - 'id');
      v_added := v_added + 1;
    else
      -- keep existing values for any column the import leaves blank
      perform public.save_item(p_token,
        (select to_jsonb(i) from public.items i where i.id = v_existing)
        || coalesce((select jsonb_object_agg(e.k, e.v) from jsonb_each(r - 'name' - 'id') as e(k, v)
                      where e.v <> 'null'::jsonb and e.v <> '""'::jsonb), '{}'::jsonb)
        || jsonb_build_object('adjust_note', 'Import'));
      v_updated := v_updated + 1;
    end if;
  end loop;
  return jsonb_build_object('added', v_added, 'updated', v_updated);
end $$;

-- Record a delivery. p_lines: [{"item_id": "...", "qty": 24}]
create or replace function public.receive_stock(p_token uuid, p_lines jsonb, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); l jsonb; v_qty int; v_n int := 0;
begin
  for l in select * from jsonb_array_elements(p_lines) loop
    v_qty := (l->>'qty')::int;
    continue when v_qty is null or v_qty = 0;
    if v_qty < 0 or v_qty > 100000 then perform krd_private.err('Invalid quantity.'); end if;
    update public.items set on_hand = on_hand + v_qty, updated_at = now() where id = (l->>'item_id')::uuid and active;
    if not found then perform krd_private.err('Item not found.'); end if;
    insert into public.transactions(item_id, staff_id, kind, qty, note)
    values ((l->>'item_id')::uuid, s.id, 'receive', v_qty, nullif(trim(coalesce(p_note,'')),''));
    v_n := v_n + 1;
  end loop;
  perform krd_private.refresh_alerts();
  return jsonb_build_object('lines', v_n);
end $$;

-- Ledger for reports. Dates are Brisbane calendar days (inclusive).
create or replace function public.list_transactions(p_token uuid, p_from date, p_to date, p_kind text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return coalesce((select jsonb_agg(x order by x.id desc) from (
    select t.id, t.kind, t.qty, t.note, t.created_at, t.undone, t.exported_at,
           it.id as item_id, it.name as item, it.category, it.unit, it.code, st.name as who
      from public.transactions t join public.items it on it.id = t.item_id left join public.staff st on st.id = t.staff_id
     where t.created_at >= (p_from::timestamp at time zone 'Australia/Brisbane')
       and t.created_at <  ((p_to + 1)::timestamp at time zone 'Australia/Brisbane')
       and (p_kind is null or t.kind = p_kind)
     order by t.id desc limit 5000) x), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
--  ADMIN — TRACKS EXPORT (what still needs entering manually)
-- ---------------------------------------------------------------------
create or replace function public.tracks_pending(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return jsonb_build_object(
    'by_item', coalesce((select jsonb_agg(x order by lower(x.item)) from (
        select it.name as item, it.code, it.unit, sum(-t.qty)::int as qty, count(*) as entries,
               min(t.created_at) as first_at, max(t.created_at) as last_at
          from public.transactions t join public.items it on it.id = t.item_id
         where t.kind = 'take' and not t.undone and t.exported_at is null
         group by it.id, it.name, it.code, it.unit) x), '[]'::jsonb),
    'lines', coalesce((select jsonb_agg(x order by x.id) from (
        select t.id, t.created_at, it.name as item, it.code, it.unit, -t.qty as qty, st.name as who, t.note
          from public.transactions t join public.items it on it.id = t.item_id left join public.staff st on st.id = t.staff_id
         where t.kind = 'take' and not t.undone and t.exported_at is null) x), '[]'::jsonb),
    'max_id', (select max(id) from public.transactions where kind = 'take' and not undone and exported_at is null));
end $$;

-- Marks everything up to p_max_id as entered (so takes logged meanwhile aren't skipped).
create or replace function public.tracks_mark_entered(p_token uuid, p_max_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_n int;
begin
  update public.transactions set exported_at = now()
   where kind = 'take' and not undone and exported_at is null and id <= p_max_id;
  get diagnostics v_n = row_count;
  return jsonb_build_object('marked', v_n);
end $$;

-- ---------------------------------------------------------------------
--  ADMIN — BLIND STOCKTAKE
--  While counting, the system quantity is never sent to the phone.
--  Each count stores the system qty at that moment, so takes that happen
--  during a long stocktake are handled correctly when it is completed.
-- ---------------------------------------------------------------------
create or replace function public.start_stocktake(p_token uuid, p_note text default null)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); v_id uuid;
begin
  select id into v_id from public.stocktakes where status = 'open';
  if v_id is not null then return v_id; end if;
  insert into public.stocktakes(note, started_by) values (nullif(trim(coalesce(p_note,'')),''), s.id) returning id into v_id;
  return v_id;
end $$;

create or replace function public.get_stocktake(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); st public.stocktakes;
begin
  select * into st from public.stocktakes where status = 'open';
  if not found then return null; end if;
  return jsonb_build_object(
    'id', st.id, 'note', st.note, 'started_at', st.started_at,
    'started_by', (select name from public.staff where id = st.started_by),
    'items', coalesce((select jsonb_agg(jsonb_build_object(
                'id', i.id, 'name', i.name, 'category', i.category, 'unit', i.unit,
                'counted', c.counted, 'img', (select ver from public.item_images where item_id = i.id)) order by lower(i.category), lower(i.name))
              from public.items i left join public.stocktake_counts c on c.item_id = i.id and c.stocktake_id = st.id
             where i.active), '[]'::jsonb));
end $$;

create or replace function public.save_count(p_token uuid, p_stocktake_id uuid, p_item_id uuid, p_counted int)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  if not exists(select 1 from public.stocktakes where id = p_stocktake_id and status = 'open') then
    perform krd_private.err('This stocktake is no longer open.');
  end if;
  if p_counted is null then
    delete from public.stocktake_counts where stocktake_id = p_stocktake_id and item_id = p_item_id;
    return;
  end if;
  if p_counted < 0 or p_counted > 1000000 then perform krd_private.err('Invalid count.'); end if;
  insert into public.stocktake_counts(stocktake_id, item_id, counted, expected_at_count, counted_by)
  select p_stocktake_id, i.id, p_counted, i.on_hand, s.id from public.items i where i.id = p_item_id
  on conflict (stocktake_id, item_id) do update
    set counted = excluded.counted, expected_at_count = excluded.expected_at_count,
        counted_by = excluded.counted_by, counted_at = now();
end $$;

create or replace function public.complete_stocktake(p_token uuid, p_stocktake_id uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); c record;
begin
  perform 1 from public.stocktakes where id = p_stocktake_id and status = 'open' for update;
  if not found then perform krd_private.err('This stocktake is no longer open.'); end if;
  for c in select * from public.stocktake_counts where stocktake_id = p_stocktake_id loop
    if c.counted <> c.expected_at_count then
      update public.items set on_hand = on_hand + (c.counted - c.expected_at_count), updated_at = now() where id = c.item_id;
      insert into public.transactions(item_id, staff_id, kind, qty, note, stocktake_id)
      values (c.item_id, s.id, 'stocktake', c.counted - c.expected_at_count, 'Stocktake variance', p_stocktake_id);
    end if;
  end loop;
  update public.stocktakes set status = 'completed', completed_by = s.id, completed_at = now() where id = p_stocktake_id;
  perform krd_private.refresh_alerts();
  return public.stocktake_report(p_token, p_stocktake_id);
end $$;

create or replace function public.cancel_stocktake(p_token uuid, p_stocktake_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  update public.stocktakes set status = 'cancelled', completed_by = s.id, completed_at = now()
   where id = p_stocktake_id and status = 'open';
end $$;

create or replace function public.stocktake_report(p_token uuid, p_stocktake_id uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); st public.stocktakes;
begin
  select * into st from public.stocktakes where id = p_stocktake_id;
  if not found then perform krd_private.err('Stocktake not found.'); end if;
  if st.status = 'open' then perform krd_private.err('Results are hidden until the stocktake is completed.'); end if;
  return jsonb_build_object(
    'id', st.id, 'status', st.status, 'note', st.note, 'started_at', st.started_at, 'completed_at', st.completed_at,
    'started_by', (select name from public.staff where id = st.started_by),
    'completed_by', (select name from public.staff where id = st.completed_by),
    'lines', coalesce((select jsonb_agg(jsonb_build_object(
                'item', i.name, 'category', i.category, 'unit', i.unit, 'code', i.code,
                'expected', c.expected_at_count, 'counted', c.counted, 'variance', c.counted - c.expected_at_count,
                'who', (select name from public.staff where id = c.counted_by), 'counted_at', c.counted_at)
                order by abs(c.counted - c.expected_at_count) desc, lower(i.name))
              from public.stocktake_counts c join public.items i on i.id = c.item_id
             where c.stocktake_id = st.id), '[]'::jsonb),
    'not_counted', coalesce((select jsonb_agg(i.name order by lower(i.name)) from public.items i
             where i.active and i.created_at < coalesce(st.completed_at, now())
               and not exists(select 1 from public.stocktake_counts c where c.stocktake_id = st.id and c.item_id = i.id)), '[]'::jsonb));
end $$;

create or replace function public.list_stocktakes(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  return coalesce((select jsonb_agg(x order by x.started_at desc) from (
    select st.id, st.status, st.note, st.started_at, st.completed_at,
           (select name from public.staff where id = st.started_by) as started_by,
           (select count(*) from public.stocktake_counts c where c.stocktake_id = st.id) as counted,
           (select count(*) from public.stocktake_counts c where c.stocktake_id = st.id and c.counted <> c.expected_at_count) as variances
      from public.stocktakes st order by st.started_at desc limit 50) x), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
--  ADMIN — STAFF
-- ---------------------------------------------------------------------
create or replace function public.list_staff(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
            'id', id, 'name', name, 'role', role, 'active', active, 'last_login', last_login, 'can_broadcast', can_broadcast, 'must_change_pin', must_change_pin, 'position', position,
            'locked', (locked_until is not null and locked_until > now())) order by active desc, lower(name))
          from public.staff), '[]'::jsonb);
end $$;

-- p_person: {id?, name, role, active, pin?}  (pin required for new people)
create or replace function public.save_staff(p_token uuid, p_person jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); v_id uuid := nullif(p_person->>'id','')::uuid;
        v_pin text := nullif(p_person->>'pin',''); v_role text := coalesce(p_person->>'role','staff');
        v_active boolean := coalesce((p_person->>'active')::boolean, true);
        v_bc boolean := coalesce((p_person->>'can_broadcast')::boolean, false);
        v_pos text := coalesce(nullif(p_person->>'position',''), 'other');
begin
  if coalesce(trim(p_person->>'name'),'') = '' then perform krd_private.err('Name is required.'); end if;
  if v_pin is not null and v_pin !~ '^[0-9]{4,8}$' then perform krd_private.err('PIN must be 4 to 8 digits.'); end if;
  if v_role not in ('staff','administrator','admin') then perform krd_private.err('Invalid role.'); end if;
  if s.role = 'administrator' then
    if v_role = 'admin' then perform krd_private.err('Only a Manager can make someone a Manager.'); end if;
    if v_id is not null and (select role from public.staff where id = v_id) = 'admin' then
      perform krd_private.err('Only a Manager can change a Manager''s details.');
    end if;
    -- TOI-broadcast permission is a Manager decision: keep whatever it was
    v_bc := coalesce((select can_broadcast from public.staff where id = v_id), false);
  end if;
  if v_pos not in ('driver','guard','other') then perform krd_private.err('Position must be Driver, Guard or Other.'); end if;
  if v_id is null then
    v_pin := coalesce(v_pin, nullif(krd_private.setting('default_pin'), ''), '0000');
    insert into public.staff(name, pin_hash, role, active, can_broadcast, must_change_pin, position)
    values (trim(p_person->>'name'), crypt(v_pin, gen_salt('bf', 8)), v_role, v_active, v_bc, true, v_pos)
    returning id into v_id;
    perform krd_private.uniform_relink();
    return jsonb_build_object('id', v_id, 'pin', v_pin);
  else
    if v_id = s.id and (v_role <> s.role or not v_active) then
      perform krd_private.err('You can''t change your own access level or remove yourself.');
    end if;
    update public.staff set name = trim(p_person->>'name'), role = v_role, active = v_active, can_broadcast = v_bc, position = v_pos,
           pin_hash = case when v_pin is not null then crypt(v_pin, gen_salt('bf', 8)) else pin_hash end,
           must_change_pin = case when v_pin is not null and v_id <> s.id then true else must_change_pin end,
           failed_attempts = case when v_pin is not null then 0 else failed_attempts end,
           locked_until = case when v_pin is not null then null else locked_until end
     where id = v_id;
    if not v_active or v_pin is not null then delete from public.sessions where staff_id = v_id and v_id <> s.id; end if;
    perform krd_private.uniform_relink();
  end if;
  return jsonb_build_object('id', v_id);
exception when unique_violation then
  perform krd_private.err('Someone with that name already exists.');
end $$;

-- ---------------------------------------------------------------------
--  ADMIN — SETTINGS & EMAIL
-- ---------------------------------------------------------------------
create or replace function public.get_settings(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_key text := krd_private.setting('resend_api_key');
begin
  return jsonb_build_object(
    'alert_email', krd_private.setting('alert_email'),
    'email_from', krd_private.setting('email_from'),
    'instant_alerts', krd_private.setting('instant_alerts') = 'true',
    'daily_summary', krd_private.setting('daily_summary') = 'true',
    'app_url', krd_private.setting('app_url'),
    'default_pin', krd_private.setting('default_pin'),
    'resend_key_set', v_key <> '',
    'resend_key_hint', case when length(v_key) > 6 then '••••' || right(v_key, 4) else '' end,
    'email_ready', v_key <> '' and krd_private.setting('alert_email') <> '',
    'cron_ready', exists(select 1 from pg_extension where extname = 'pg_cron'),
    'net_ready', exists(select 1 from pg_extension where extname = 'pg_net'));
end $$;

create or replace function public.save_settings(p_token uuid, p_settings jsonb)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); k text;
begin
  foreach k in array array['alert_email','email_from','app_url'] loop
    if p_settings ? k then
      update public.settings set value = trim(coalesce(p_settings->>k,'')) where key = k;
    end if;
  end loop;
  if p_settings ? 'default_pin' then
    if coalesce(p_settings->>'default_pin','') !~ '^[0-9]{4}$' then perform krd_private.err('Default PIN must be 4 digits.'); end if;
    insert into public.settings(key, value) values ('default_pin', p_settings->>'default_pin')
    on conflict (key) do update set value = excluded.value;
  end if;
  foreach k in array array['instant_alerts','daily_summary'] loop
    if p_settings ? k then
      update public.settings set value = case when (p_settings->>k)::boolean then 'true' else 'false' end where key = k;
    end if;
  end loop;
  if coalesce(trim(p_settings->>'resend_api_key'),'') <> '' then
    update public.settings set value = trim(p_settings->>'resend_api_key') where key = 'resend_api_key';
  end if;
end $$;

create or replace function public.send_test_email(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_req bigint;
begin
  if krd_private.setting('resend_api_key') = '' or krd_private.setting('alert_email') = '' then
    perform krd_private.err('Add your alert email and Resend API key first.');
  end if;
  v_req := krd_private.send_email('Test email from Kippa Crew',
    '<div style="font-family:Arial,sans-serif"><h2 style="color:#00768C">It works!</h2><p>Reorder alerts and the daily summary will arrive at this address.</p></div>');
  return jsonb_build_object('request_id', v_req);
end $$;

-- Shows whether recent emails were accepted by Resend.
create or replace function public.email_status(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v jsonb;
begin
  begin
    execute $q$
      select coalesce(jsonb_agg(x order by x.id desc), '[]'::jsonb) from (
        select l.id, l.subject, l.created_at, r.status_code, left(coalesce(r.content::text, r.error_msg, ''), 300) as detail
          from public.email_log l left join net._http_response r on r.id = l.request_id
         order by l.id desc limit 10) x $q$ into v;
  exception when others then
    select coalesce(jsonb_agg(x order by x.id desc), '[]'::jsonb) into v
      from (select id, subject, created_at, null::int as status_code, '' as detail from public.email_log order by id desc limit 10) x;
  end;
  return v;
end $$;

-- Daily summary email (scheduled below for 7:00am Brisbane).
create or replace function krd_private.send_daily_summary()
returns void language plpgsql security definer set search_path = public as $$
declare v_low text; v_used text; v_n_low int; v_url text := krd_private.setting('app_url'); v_uni text; v_sug int;
        v_from timestamptz := (date_trunc('day', now() at time zone 'Australia/Brisbane') - interval '1 day') at time zone 'Australia/Brisbane';
        v_to   timestamptz := date_trunc('day', now() at time zone 'Australia/Brisbane') at time zone 'Australia/Brisbane';
begin
  if krd_private.setting('daily_summary') <> 'true' then return; end if;
  select count(*), string_agg(format('<tr><td style="padding:5px 10px;border-bottom:1px solid #eee">%s</td><td style="padding:5px 10px;border-bottom:1px solid #eee;text-align:right;color:#b42318"><b>%s</b></td><td style="padding:5px 10px;border-bottom:1px solid #eee;text-align:right">%s</td><td style="padding:5px 10px;border-bottom:1px solid #eee;text-align:right"><b>%s %s</b></td></tr>',
                                     krd_private.html_escape(i.name), i.on_hand, i.par, krd_private.suggest_order(i), krd_private.html_escape(i.unit)), '' order by i.name)
    into v_n_low, v_low
    from public.items i where i.active and i.par > 0 and i.on_hand <= i.par;

  select string_agg(format('<tr><td style="padding:5px 10px;border-bottom:1px solid #eee">%s</td><td style="padding:5px 10px;border-bottom:1px solid #eee;text-align:right">%s %s</td></tr>',
                           krd_private.html_escape(x.name), x.q, krd_private.html_escape(x.unit)), '' order by x.q desc)
    into v_used
    from (select it.name, it.unit, sum(-t.qty) q from public.transactions t join public.items it on it.id = t.item_id
           where t.kind = 'take' and not t.undone and t.created_at >= v_from and t.created_at < v_to
           group by it.name, it.unit) x;

  select string_agg(format('<tr><td style="padding:5px 10px;border-bottom:1px solid #eee">%s</td><td style="padding:5px 10px;border-bottom:1px solid #eee">%s</td><td style="padding:5px 10px;border-bottom:1px solid #eee">%s</td></tr>',
                           krd_private.html_escape(u.order_number), krd_private.html_escape(coalesce(nullif(u.person_name, ''), '—')),
                           case when u.status = 'arrived' then 'Waiting to be collected since ' || to_char(u.arrived_at at time zone 'Australia/Brisbane', 'DD/MM')
                                else 'On its way (sent ' || to_char(u.created_at at time zone 'Australia/Brisbane', 'DD/MM') || ')' end), '' order by u.status, u.id)
    into v_uni
    from public.uniform_orders u
   where u.status = 'arrived' and u.arrived_at < now() - interval '1 day'
      or u.status = 'in_transit' and u.created_at < now() - interval '5 days';

  select count(*) into v_sug from public.suggestions where status = 'new';

  if v_n_low = 0 and v_used is null and v_uni is null and v_sug = 0 then return; end if;  -- nothing to say

  perform krd_private.send_email(
    format('Daily stores summary — %s to reorder', v_n_low),
    '<div style="font-family:Arial,sans-serif;max-width:560px"><h2 style="color:#00768C;margin:0 0 10px">Kippa Crew — daily stores summary</h2>'
    || case when v_n_low > 0 then
         '<h3 style="margin:14px 0 6px">To reorder</h3><table style="border-collapse:collapse;width:100%;font-size:14px"><tr style="background:#f3f6f4"><th style="padding:5px 10px;text-align:left">Item</th><th style="padding:5px 10px;text-align:right">On hand</th><th style="padding:5px 10px;text-align:right">Par</th><th style="padding:5px 10px;text-align:right">Suggested order</th></tr>' || v_low || '</table>'
       else '<p>Everything is above par. 👍</p>' end
    || case when v_used is not null then
         '<h3 style="margin:18px 0 6px">Taken yesterday</h3><table style="border-collapse:collapse;width:100%;font-size:14px">' || v_used || '</table>'
       else '' end
    || case when v_uni is not null then
         '<h3 style="margin:18px 0 6px">Uniform orders to chase</h3><table style="border-collapse:collapse;width:100%;font-size:14px">' || v_uni || '</table>'
       else '' end
    || case when v_sug > 0 then
         format('<h3 style="margin:18px 0 6px">Suggestion box</h3><p>%s new anonymous suggestion%s waiting in the app.</p>', v_sug, case when v_sug = 1 then '' else 's' end)
       else '' end
    || case when v_url <> '' then format('<p style="margin-top:16px"><a href="%s">Open the app</a></p>', v_url) else '' end
    || '</div>');
end $$;

do $$ begin
  if exists(select 1 from pg_extension where extname = 'pg_cron') then
    execute $c$ select cron.schedule('krd-daily-summary', '0 21 * * *', 'select krd_private.send_daily_summary()') $c$;  -- 21:00 UTC = 7:00am Brisbane
  end if;
exception when others then raise notice 'Could not schedule daily summary: %', sqlerrm;
end $$;

-- ---------------------------------------------------------------------
--  BULLETIN BOARD
--  Everyone can post a bulletin under a category, comment, and "like".
--  Posts show the poster's name (this is not the anonymous suggestion box).
--  Authors can edit / delete / mark their own posts as sorted. Managers and
--  Administrators can pin or remove anything and manage the categories.
--  People who are removed from the depot disappear from the board with them.
-- ---------------------------------------------------------------------
create table if not exists public.board_categories (
  id     serial primary key,
  name   text not null check (length(name) between 1 and 30),
  emoji  text not null default '💬' check (length(emoji) between 1 and 8),
  sort   int  not null default 100,
  active boolean not null default true
);
create unique index if not exists board_cat_name_uq on public.board_categories (lower(name));
insert into public.board_categories(name, emoji, sort)
select v.name, v.emoji, v.sort
  from (values ('General', '💬', 10), ('Social & events', '🎉', 20), ('For sale / Wanted', '🛒', 30),
               ('Shift swaps', '🔄', 40), ('Lost & found', '🔎', 50), ('Tips & gear', '🛠️', 60),
               ('Shout-outs', '👏', 70)) as v(name, emoji, sort)
 where not exists (select 1 from public.board_categories);

create table if not exists public.board_posts (
  id            bigserial primary key,
  author_id     uuid not null references public.staff(id),
  category_id   int  not null references public.board_categories(id),
  title         text not null check (length(title) between 1 and 120),
  body          text not null default '' check (length(body) <= 3000),
  pinned        boolean not null default false,
  resolved      boolean not null default false,
  deleted       boolean not null default false,
  created_at    timestamptz not null default now(),
  edited_at     timestamptz,
  last_activity timestamptz not null default now()
);
create index if not exists board_posts_idx on public.board_posts (created_at desc) where not deleted;
create index if not exists board_posts_cat_idx on public.board_posts (category_id);

create table if not exists public.board_comments (
  id         bigserial primary key,
  post_id    bigint not null references public.board_posts(id) on delete cascade,
  author_id  uuid not null references public.staff(id),
  body       text not null check (length(body) between 1 and 1000),
  deleted    boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists board_comments_idx on public.board_comments (post_id, id);

create table if not exists public.board_likes (
  post_id  bigint not null references public.board_posts(id) on delete cascade,
  staff_id uuid   not null references public.staff(id) on delete cascade,
  primary key (post_id, staff_id)
);

do $$
declare t text;
begin
  foreach t in array array['board_categories','board_posts','board_comments','board_likes'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public', t);
    begin execute format('revoke all on public.%I from anon, authenticated', t);
    exception when undefined_object then null; end;
  end loop;
end $$;

-- Categories people can post in (managers also see hidden ones when p_all is true)
create or replace function public.list_board_categories(p_token uuid, p_all boolean default false)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'emoji', c.emoji, 'active', c.active,
                     'posts', (select count(*) from public.board_posts p where p.category_id = c.id and not p.deleted))
                   order by c.sort, c.id)
                     from public.board_categories c
                    where c.active or (p_all and s.role in ('admin','administrator'))), '[]'::jsonb);
end $$;

-- Add (p_id null) or change a category — Manager / Administrator
create or replace function public.save_board_category(p_token uuid, p_id int, p_name text, p_emoji text, p_active boolean default true)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); v_id int := p_id; v_name text := trim(coalesce(p_name, ''));
        v_emoji text := coalesce(nullif(trim(coalesce(p_emoji, '')), ''), '💬');
begin
  if v_name = '' then perform krd_private.err('Give the category a name.'); end if;
  if length(v_name) > 30 then perform krd_private.err('Keep the category name to 30 letters or fewer.'); end if;
  if length(v_emoji) > 8 then perform krd_private.err('Use a single emoji.'); end if;
  if v_id is null then
    if (select count(*) from public.board_categories) >= 30 then perform krd_private.err('That''s plenty of categories — hide or delete one first.'); end if;
    insert into public.board_categories(name, emoji, sort, active)
    values (v_name, v_emoji, coalesce((select max(sort) from public.board_categories), 0) + 10, coalesce(p_active, true)) returning id into v_id;
  else
    update public.board_categories set name = v_name, emoji = v_emoji, active = coalesce(p_active, true) where id = v_id;
    if not found then perform krd_private.err('Category not found.'); end if;
  end if;
  return jsonb_build_object('id', v_id);
exception when unique_violation then
  perform krd_private.err('There''s already a category with that name.');
end $$;

-- Only a category that has never been used can be deleted; otherwise hide it
create or replace function public.delete_board_category(p_token uuid, p_id int)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  if exists(select 1 from public.board_posts where category_id = p_id) then
    perform krd_private.err('This category has posts in it, so hide it instead.');
  end if;
  delete from public.board_categories where id = p_id;
end $$;

-- The list of bulletins. Filters: category, search words, include "sorted" ones. 30 per page.
create or replace function public.list_board_posts(p_token uuid, p_category int default null, p_q text default null,
                                                   p_show_resolved boolean default false, p_sort text default 'new', p_offset int default 0)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_q text := lower(trim(coalesce(p_q, ''))); v_off int := greatest(coalesce(p_offset, 0), 0);
        v_sort text := case when p_sort in ('active','liked') then p_sort else 'new' end; v jsonb;
begin
  with base as (
    select p.id, p.title, p.body, p.pinned, p.resolved, p.created_at, p.last_activity, p.author_id,
           st.name as an, st.role as ar, c.id as cid, c.name as cname, c.emoji as cemoji,
           (select count(*) from public.board_likes l where l.post_id = p.id) as likes,
           exists(select 1 from public.board_likes l where l.post_id = p.id and l.staff_id = s.id) as liked,
           (select count(*) from public.board_comments m join public.staff ms on ms.id = m.author_id and ms.active
             where m.post_id = p.id and not m.deleted) as comments
      from public.board_posts p
      join public.staff st on st.id = p.author_id and st.active
      join public.board_categories c on c.id = p.category_id
     where not p.deleted
       and (p_category is null or p.category_id = p_category)
       and (coalesce(p_show_resolved, false) or not p.resolved)
       and (v_q = '' or position(v_q in lower(p.title || ' ' || p.body || ' ' || st.name)) > 0)
  ), ranked as (
    select b.*, row_number() over (order by b.pinned desc,
                                            case when v_sort = 'liked' then b.likes else 0 end desc,
                                            case when v_sort = 'active' then b.last_activity else b.created_at end desc, b.id desc) as rn
      from base b)
  select jsonb_build_object(
           'posts', coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'preview', left(r.body, 200), 'long', length(r.body) > 200,
                       'category', jsonb_build_object('id', r.cid, 'name', r.cname, 'emoji', r.cemoji),
                       'author', r.an, 'author_role', r.ar, 'mine', r.author_id = s.id, 'pinned', r.pinned, 'resolved', r.resolved,
                       'created_at', r.created_at, 'likes', r.likes, 'liked', r.liked, 'comments', r.comments)
                       order by r.rn) filter (where r.rn > v_off and r.rn <= v_off + 30), '[]'::jsonb),
           'more', coalesce(bool_or(r.rn > v_off + 30), false),
           'total', count(*))
    into v from ranked r;
  return v;
end $$;

-- One post with its comments
create or replace function public.get_board_post(p_token uuid, p_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); p public.board_posts; a public.staff; c public.board_categories; v_office boolean := s.role in ('admin','administrator');
begin
  select * into p from public.board_posts where id = p_id and not deleted;
  if not found then perform krd_private.err('That bulletin is no longer there.'); end if;
  select * into a from public.staff where id = p.author_id;
  if not a.active then perform krd_private.err('That bulletin is no longer there.'); end if;
  select * into c from public.board_categories where id = p.category_id;
  return jsonb_build_object(
    'post', jsonb_build_object('id', p.id, 'title', p.title, 'body', p.body,
              'category', jsonb_build_object('id', c.id, 'name', c.name, 'emoji', c.emoji),
              'author', a.name, 'author_role', a.role, 'mine', p.author_id = s.id, 'pinned', p.pinned, 'resolved', p.resolved,
              'created_at', p.created_at, 'edited_at', p.edited_at,
              'likes', (select count(*) from public.board_likes l where l.post_id = p.id),
              'liked', exists(select 1 from public.board_likes l where l.post_id = p.id and l.staff_id = s.id),
              'can_edit', p.author_id = s.id, 'can_remove', p.author_id = s.id or v_office, 'can_pin', v_office),
    'comments', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'body', m.body, 'author', ms.name, 'author_role', ms.role,
                                  'mine', m.author_id = s.id, 'created_at', m.created_at, 'can_remove', m.author_id = s.id or v_office)
                                  order by m.id)
                            from public.board_comments m join public.staff ms on ms.id = m.author_id and ms.active
                           where m.post_id = p.id and not m.deleted), '[]'::jsonb));
end $$;

-- New post (p_id null) or edit your own post
create or replace function public.save_board_post(p_token uuid, p_id bigint, p_category int, p_title text, p_body text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_id bigint := p_id; v_title text := trim(coalesce(p_title, '')); v_body text := trim(coalesce(p_body, ''));
        p public.board_posts;
begin
  if v_title = '' then perform krd_private.err('Give your bulletin a title.'); end if;
  if length(v_title) > 120 then perform krd_private.err('Keep the title to 120 letters or fewer.'); end if;
  if length(v_body) > 3000 then perform krd_private.err('That''s a bit long — keep it under 3000 letters.'); end if;
  if v_id is null then
    if not exists(select 1 from public.board_categories where id = p_category and active) then perform krd_private.err('Pick a category.'); end if;
    if (select count(*) from public.board_posts where author_id = s.id and created_at > now() - interval '1 hour') >= 10 then
      perform krd_private.err('That''s a lot of bulletins — try again in a little while.');
    end if;
    insert into public.board_posts(author_id, category_id, title, body) values (s.id, p_category, v_title, v_body) returning id into v_id;
  else
    select * into p from public.board_posts where id = v_id and not deleted;
    if not found then perform krd_private.err('That bulletin is no longer there.'); end if;
    if p.author_id <> s.id then perform krd_private.err('You can only edit your own bulletins.'); end if;
    if p_category <> p.category_id and not exists(select 1 from public.board_categories where id = p_category and active) then
      perform krd_private.err('Pick a category.');
    end if;
    update public.board_posts set title = v_title, body = v_body, category_id = p_category, edited_at = now() where id = v_id;
  end if;
  return jsonb_build_object('id', v_id);
end $$;

-- Remove a bulletin (the author, or a Manager / Administrator)
create or replace function public.delete_board_post(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); p public.board_posts;
begin
  select * into p from public.board_posts where id = p_id and not deleted;
  if not found then return; end if;
  if p.author_id <> s.id and s.role not in ('admin','administrator') then perform krd_private.err('You can only remove your own bulletins.'); end if;
  update public.board_posts set deleted = true, pinned = false where id = p_id;
end $$;

-- Pin to the top (Manager / Administrator), up to 5 at a time
create or replace function public.pin_board_post(p_token uuid, p_id bigint, p_on boolean)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  if not exists(select 1 from public.board_posts where id = p_id and not deleted) then perform krd_private.err('That bulletin is no longer there.'); end if;
  if p_on and (select count(*) from public.board_posts where pinned and not deleted and id <> p_id) >= 5 then
    perform krd_private.err('Five bulletins are already pinned — unpin one first.');
  end if;
  update public.board_posts set pinned = coalesce(p_on, false) where id = p_id;
end $$;

-- "Sorted" = sold / found / swapped. Author or a Manager / Administrator.
create or replace function public.resolve_board_post(p_token uuid, p_id bigint, p_on boolean)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); p public.board_posts;
begin
  select * into p from public.board_posts where id = p_id and not deleted;
  if not found then perform krd_private.err('That bulletin is no longer there.'); end if;
  if p.author_id <> s.id and s.role not in ('admin','administrator') then perform krd_private.err('Only the person who posted it can mark it sorted.'); end if;
  update public.board_posts set resolved = coalesce(p_on, false) where id = p_id;
end $$;

-- Like / un-like
create or replace function public.like_board_post(p_token uuid, p_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_liked boolean;
begin
  if not exists(select 1 from public.board_posts where id = p_id and not deleted) then perform krd_private.err('That bulletin is no longer there.'); end if;
  if exists(select 1 from public.board_likes where post_id = p_id and staff_id = s.id) then
    delete from public.board_likes where post_id = p_id and staff_id = s.id; v_liked := false;
  else
    insert into public.board_likes(post_id, staff_id) values (p_id, s.id) on conflict do nothing; v_liked := true;
  end if;
  return jsonb_build_object('liked', v_liked, 'likes', (select count(*) from public.board_likes where post_id = p_id));
end $$;

create or replace function public.add_board_comment(p_token uuid, p_post bigint, p_body text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_body text := trim(coalesce(p_body, '')); v_id bigint;
begin
  if v_body = '' then perform krd_private.err('Write something first.'); end if;
  if length(v_body) > 1000 then perform krd_private.err('Keep comments under 1000 letters.'); end if;
  if not exists(select 1 from public.board_posts where id = p_post and not deleted) then perform krd_private.err('That bulletin is no longer there.'); end if;
  if (select count(*) from public.board_comments where author_id = s.id and created_at > now() - interval '1 hour') >= 30 then
    perform krd_private.err('Slow down a little — too many comments.');
  end if;
  insert into public.board_comments(post_id, author_id, body) values (p_post, s.id, v_body) returning id into v_id;
  update public.board_posts set last_activity = now() where id = p_post;
  return jsonb_build_object('id', v_id);
end $$;

create or replace function public.delete_board_comment(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); m public.board_comments;
begin
  select * into m from public.board_comments where id = p_id and not deleted;
  if not found then return; end if;
  if m.author_id <> s.id and s.role not in ('admin','administrator') then perform krd_private.err('You can only remove your own comments.'); end if;
  update public.board_comments set deleted = true where id = p_id;
end $$;

-- Called when someone opens the board, so the "new" badge clears.
-- Returns when they last looked, so the app can mark what's new since then.
drop function if exists public.seen_board(uuid);
create or replace function public.seen_board(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  update public.staff set board_seen = now() where id = s.id;
  return jsonb_build_object('prev', s.board_seen);
end $$;

-- Number behind the red badge: bulletins from others since you last looked + comments on your own bulletins
create or replace function krd_private.board_new_for(p_staff public.staff)
returns int language sql stable security definer set search_path = public as $$
  select (
    (select count(*) from public.board_posts p join public.staff st on st.id = p.author_id and st.active
      where not p.deleted and p.author_id <> p_staff.id and p.created_at > p_staff.board_seen)
  + (select count(*) from public.board_comments c
       join public.board_posts p on p.id = c.post_id
       join public.staff cs on cs.id = c.author_id and cs.active
      where not c.deleted and not p.deleted and p.author_id = p_staff.id and c.author_id <> p_staff.id and c.created_at > p_staff.board_seen)
  )::int
$$;

-- ---------------------------------------------------------------------
--  ITEM PHOTOS (one photo per item, resized on the phone before upload)
-- ---------------------------------------------------------------------
-- (the item_images table is created with the other tables near the top)

create or replace function public.set_item_image(p_token uuid, p_item_id uuid, p_mime text, p_data text)
returns bigint language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_bytes bytea; v_ver bigint := (extract(epoch from clock_timestamp()) * 1000)::bigint;
begin
  if not exists(select 1 from public.items where id = p_item_id) then perform krd_private.err('Item not found.'); end if;
  if p_mime not in ('image/jpeg','image/png','image/webp') then perform krd_private.err('Photos must be JPG, PNG or WebP.'); end if;
  begin v_bytes := decode(p_data, 'base64'); exception when others then perform krd_private.err('The photo could not be read.'); end;
  if length(v_bytes) > 1536 * 1024 then perform krd_private.err('That photo is too large (max 1.5 MB).'); end if;
  insert into public.item_images(item_id, mime, data, ver) values (p_item_id, p_mime, v_bytes, v_ver)
  on conflict (item_id) do update set mime = excluded.mime, data = excluded.data, ver = excluded.ver, updated_at = now();
  return v_ver;
end $$;

create or replace function public.remove_item_image(p_token uuid, p_item_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  delete from public.item_images where item_id = p_item_id;
end $$;

-- Photos for up to 40 items at a time: [{id, ver, mime, data(base64)}]
create or replace function public.item_images(p_token uuid, p_ids uuid[])
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', ii.item_id, 'ver', ii.ver, 'mime', ii.mime,
                                    'data', translate(encode(ii.data, 'base64'), E'\n', '')))
                     from public.item_images ii where ii.item_id = any(p_ids[1:40])), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
--  TOI BROADCASTS
--  Managers, and anyone ticked "Can send TOI broadcasts", can send a
--  notice to everyone, with PDF / image attachments, an optional
--  "urgent" pop-up and "read & understood" acknowledgement tracking.
--  Files are stored in the database (bytea) so they are protected by the
--  same PIN sessions as everything else. Max 6 files, 10 MB each.
-- ---------------------------------------------------------------------
create table if not exists public.broadcasts (
  id           bigserial primary key,
  sender_id    uuid not null references public.staff(id),
  title        text not null check (length(title) between 1 and 150),
  body         text not null default '' check (length(body) <= 5000),
  urgent       boolean not null default false,
  require_ack  boolean not null default true,
  kind         text not null default 'toi',
  published    boolean not null default false,
  deleted      boolean not null default false,
  created_at   timestamptz not null default now(),
  published_at timestamptz
);
alter table public.broadcasts add column if not exists kind text not null default 'toi';
do $$ begin
  alter table public.broadcasts add constraint broadcasts_kind_chk check (kind in ('toi','depot'));
exception when duplicate_object then null; end $$;
create index if not exists broadcasts_pub_idx on public.broadcasts(published_at desc) where published and not deleted;

create table if not exists public.broadcast_files (
  id           bigserial primary key,
  broadcast_id bigint not null references public.broadcasts(id) on delete cascade,
  name         text not null,
  mime         text not null,
  size         int  not null,
  data         bytea not null,
  created_at   timestamptz not null default now()
);
create index if not exists bfiles_b_idx on public.broadcast_files(broadcast_id);

create table if not exists public.broadcast_reads (
  broadcast_id bigint not null references public.broadcasts(id) on delete cascade,
  staff_id     uuid not null references public.staff(id) on delete cascade,
  seen_at      timestamptz,
  acked_at     timestamptz,
  primary key (broadcast_id, staff_id)
);

do $$
declare t text;
begin
  foreach t in array array['broadcasts','broadcast_files','broadcast_reads'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public', t);
    begin execute format('revoke all on public.%I from anon, authenticated', t);
    exception when undefined_object then null; end;
  end loop;
end $$;

create or replace function krd_private.can_send(s public.staff) returns boolean
language sql immutable as $$ select s.role in ('admin','administrator') or s.can_broadcast $$;

create or replace function krd_private.kind_label(k text) returns text
language sql immutable as $$ select case when k = 'depot' then 'Depot Announcement' else 'TOI Broadcast' end $$;

create or replace function krd_private.unseen_broadcasts(p_staff uuid) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.broadcasts b
   where b.published and not b.deleted and b.sender_id <> p_staff
     and not exists(select 1 from public.broadcast_reads r where r.broadcast_id = b.id and r.staff_id = p_staff and r.seen_at is not null)
$$;

-- Urgent broadcasts (last 14 days) this person still has to read / acknowledge.
create or replace function krd_private.urgent_broadcasts(p_staff uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', b.id, 'title', b.title, 'at', b.published_at, 'kind_label', krd_private.kind_label(b.kind),
           'who', (select name from public.staff where id = b.sender_id)) order by b.published_at desc), '[]'::jsonb)
    from public.broadcasts b
    left join public.broadcast_reads r on r.broadcast_id = b.id and r.staff_id = p_staff
   where b.published and not b.deleted and b.urgent and b.sender_id <> p_staff
     and b.published_at > now() - interval '14 days'
     and (case when b.require_ack then r.acked_at is null else r.seen_at is null end)
$$;

create or replace function krd_private.broadcast_json(b public.broadcasts, p_me public.staff)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', b.id, 'title', b.title, 'body', b.body, 'urgent', b.urgent, 'require_ack', b.require_ack,
    'kind', b.kind, 'kind_label', krd_private.kind_label(b.kind),
    'published_at', b.published_at, 'sender', (select name from public.staff where id = b.sender_id),
    'mine', b.sender_id = p_me.id,
    'can_manage', (b.sender_id = p_me.id or p_me.role = 'admin'),
    'files', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'mime', f.mime, 'size', f.size) order by f.id)
                         from public.broadcast_files f where f.broadcast_id = b.id), '[]'::jsonb),
    'seen_at', (select seen_at from public.broadcast_reads where broadcast_id = b.id and staff_id = p_me.id),
    'acked_at', (select acked_at from public.broadcast_reads where broadcast_id = b.id and staff_id = p_me.id),
    'audience', case when b.sender_id = p_me.id or p_me.role = 'admin' then
                  (select count(*) from public.staff st where st.active and st.id <> b.sender_id) end,
    'seen_count', case when b.sender_id = p_me.id or p_me.role = 'admin' then
                  (select count(*) from public.broadcast_reads r join public.staff st on st.id = r.staff_id
                    where r.broadcast_id = b.id and st.active and st.id <> b.sender_id and r.seen_at is not null) end,
    'ack_count', case when b.sender_id = p_me.id or p_me.role = 'admin' then
                  (select count(*) from public.broadcast_reads r join public.staff st on st.id = r.staff_id
                    where r.broadcast_id = b.id and st.active and st.id <> b.sender_id and r.acked_at is not null) end)
$$;

-- Step 1: create a draft (not visible to anyone yet)
create or replace function public.create_broadcast(p_token uuid, p_title text, p_body text, p_urgent boolean, p_require_ack boolean)
returns bigint language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); v_id bigint;
begin
  if not krd_private.can_send(s) then perform krd_private.err('You are not allowed to send broadcasts.'); end if;
  if coalesce(trim(p_title),'') = '' then perform krd_private.err('Give the broadcast a title.'); end if;
  -- tidy up abandoned drafts from this sender
  delete from public.broadcasts where sender_id = s.id and not published and created_at < now() - interval '1 day';
  insert into public.broadcasts(sender_id, title, body, urgent, require_ack, kind)
  values (s.id, left(trim(p_title), 150), left(coalesce(trim(p_body),''), 5000), coalesce(p_urgent,false), coalesce(p_require_ack,true),
          case when s.role = 'administrator' then 'depot' else 'toi' end)
  returning id into v_id;
  return v_id;
end $$;

-- Step 2: attach files one at a time (base64), so each upload stays small
create or replace function public.add_broadcast_file(p_token uuid, p_broadcast_id bigint, p_name text, p_mime text, p_data text)
returns bigint language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); b public.broadcasts; v_bytes bytea; v_id bigint;
begin
  select * into b from public.broadcasts where id = p_broadcast_id;
  if not found or b.sender_id <> s.id or b.published then perform krd_private.err('Draft not found.'); end if;
  if p_mime not in ('application/pdf','image/jpeg','image/png','image/webp','image/gif') then
    perform krd_private.err('Only PDF and image files (JPG, PNG, WebP, GIF) can be attached.');
  end if;
  if (select count(*) from public.broadcast_files where broadcast_id = b.id) >= 6 then perform krd_private.err('Maximum 6 attachments.'); end if;
  begin v_bytes := decode(p_data, 'base64');
  exception when others then perform krd_private.err('The file could not be read.'); end;
  if length(v_bytes) > 10 * 1024 * 1024 then perform krd_private.err(format('%s is larger than 10 MB.', p_name)); end if;
  if p_mime = 'application/pdf' and substring(v_bytes from 1 for 4) <> '\x25504446'::bytea then
    perform krd_private.err(format('%s is not a valid PDF.', p_name));
  end if;
  insert into public.broadcast_files(broadcast_id, name, mime, size, data)
  values (b.id, left(coalesce(nullif(trim(p_name),''),'attachment'), 200), p_mime, length(v_bytes), v_bytes)
  returning id into v_id;
  return v_id;
end $$;

-- Step 3: send it
create or replace function public.publish_broadcast(p_token uuid, p_broadcast_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); b public.broadcasts;
begin
  update public.broadcasts set published = true, published_at = now()
   where id = p_broadcast_id and sender_id = s.id and not published
  returning * into b;
  if not found then perform krd_private.err('Draft not found.'); end if;
  insert into public.broadcast_reads(broadcast_id, staff_id, seen_at, acked_at) values (b.id, s.id, now(), now())
  on conflict do nothing;
  perform krd_private.push((select array_agg(id) from public.staff where active and id <> s.id),
                           case when b.urgent then '🚨 URGENT ' else (case when b.kind = 'depot' then '📢 ' else '📣 ' end) end || krd_private.kind_label(b.kind),
                           b.title || coalesce(' — from ' || s.name, ''), '#/broadcast/' || b.id, 'broadcast-' || b.id, b.urgent);
  return krd_private.broadcast_json(b, s);
end $$;

create or replace function public.list_broadcasts(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return jsonb_build_object(
    'can_send', krd_private.can_send(s),
    'send_kind', case when s.role = 'administrator' then 'depot' else 'toi' end,
    'items', coalesce((select jsonb_agg(krd_private.broadcast_json(b, s) order by b.published_at desc)
                         from (select * from public.broadcasts where published and not deleted
                               order by published_at desc limit 100) b), '[]'::jsonb));
end $$;

create or replace function public.get_broadcast(p_token uuid, p_broadcast_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); b public.broadcasts;
begin
  select * into b from public.broadcasts where id = p_broadcast_id and published and not deleted;
  if not found then perform krd_private.err('This broadcast is no longer available.'); end if;
  insert into public.broadcast_reads(broadcast_id, staff_id, seen_at) values (b.id, s.id, now())
  on conflict (broadcast_id, staff_id) do update set seen_at = coalesce(public.broadcast_reads.seen_at, now());
  return krd_private.broadcast_json(b, s);
end $$;

create or replace function public.ack_broadcast(p_token uuid, p_broadcast_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  if not exists(select 1 from public.broadcasts where id = p_broadcast_id and published and not deleted) then
    perform krd_private.err('This broadcast is no longer available.');
  end if;
  insert into public.broadcast_reads(broadcast_id, staff_id, seen_at, acked_at) values (p_broadcast_id, s.id, now(), now())
  on conflict (broadcast_id, staff_id) do update
    set seen_at = coalesce(public.broadcast_reads.seen_at, now()), acked_at = coalesce(public.broadcast_reads.acked_at, now());
end $$;

-- Returns {name, mime, data(base64)} for one attachment.
create or replace function public.get_broadcast_file(p_token uuid, p_file_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); f record;
begin
  select bf.name, bf.mime, bf.data into f
    from public.broadcast_files bf join public.broadcasts b on b.id = bf.broadcast_id
   where bf.id = p_file_id and not b.deleted and (b.published or b.sender_id = s.id);
  if not found then perform krd_private.err('File not found.'); end if;
  return jsonb_build_object('name', f.name, 'mime', f.mime, 'data', translate(encode(f.data, 'base64'), E'\n', ''));
end $$;

-- Who has seen / acknowledged (sender and managers only)
create or replace function public.broadcast_receipts(p_token uuid, p_broadcast_id bigint)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); b public.broadcasts;
begin
  select * into b from public.broadcasts where id = p_broadcast_id and published;
  if not found then perform krd_private.err('Broadcast not found.'); end if;
  if b.sender_id <> s.id and s.role <> 'admin' then perform krd_private.err('Only the sender or a manager can see this.'); end if;
  return coalesce((select jsonb_agg(jsonb_build_object('name', st.name, 'seen_at', r.seen_at, 'acked_at', r.acked_at)
                     order by (r.acked_at is null), (r.seen_at is null), lower(st.name))
                     from public.staff st left join public.broadcast_reads r on r.broadcast_id = b.id and r.staff_id = st.id
                    where st.active and st.id <> b.sender_id), '[]'::jsonb);
end $$;

-- Removes a broadcast for everyone and frees the space its files used.
create or replace function public.delete_broadcast(p_token uuid, p_broadcast_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token); b public.broadcasts;
begin
  select * into b from public.broadcasts where id = p_broadcast_id;
  if not found then return; end if;
  if b.sender_id <> s.id and s.role <> 'admin' then perform krd_private.err('Only the sender or a manager can delete this.'); end if;
  update public.broadcasts set deleted = true where id = b.id;
  delete from public.broadcast_files where broadcast_id = b.id;
end $$;

-- ---------------------------------------------------------------------
--  WHAT'S NEW (patch notes)
--  A manager publishes an update (title + bullet points). Everyone sees it
--  as a pop-up the next time they open the app, taps "Got it", and it
--  doesn't show again. People added after an update don't get old ones.
-- ---------------------------------------------------------------------
create table if not exists public.release_notes (
  id           bigserial primary key,
  title        text not null check (length(title) between 1 and 120),
  points       jsonb not null default '[]'::jsonb,
  created_by   uuid references public.staff(id),
  published_at timestamptz not null default now(),
  deleted      boolean not null default false
);
create table if not exists public.release_note_acks (
  note_id  bigint not null references public.release_notes(id) on delete cascade,
  staff_id uuid   not null references public.staff(id) on delete cascade,
  acked_at timestamptz not null default now(),
  primary key (note_id, staff_id)
);
do $$
declare t text;
begin
  foreach t in array array['release_notes','release_note_acks'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public', t);
    begin execute format('revoke all on public.%I from anon, authenticated', t);
    exception when undefined_object then null; end;
  end loop;
end $$;

create or replace function krd_private.note_json(n public.release_notes, p_me public.staff)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', n.id, 'title', n.title, 'points', n.points, 'published_at', n.published_at,
    'by', (select name from public.staff where id = n.created_by),
    'acked', exists(select 1 from public.release_note_acks a where a.note_id = n.id and a.staff_id = p_me.id),
    'seen_count', case when p_me.role = 'admin' then (select count(*) from public.release_note_acks a join public.staff st on st.id = a.staff_id
                                                     where a.note_id = n.id and st.active) end,
    'audience', case when p_me.role = 'admin' then (select count(*) from public.staff st where st.active and st.created_at <= n.published_at) end)
$$;

-- Updates this person still needs to see (newest first, max 5)
create or replace function public.whats_new_pending(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(krd_private.note_json(n, s) order by n.published_at desc) from (
    select * from public.release_notes n
     where not n.deleted and n.published_at >= s.created_at
       and not exists(select 1 from public.release_note_acks a where a.note_id = n.id and a.staff_id = s.id)
     order by n.published_at desc limit 5) n), '[]'::jsonb);
end $$;

create or replace function public.ack_whats_new(p_token uuid, p_ids bigint[])
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  insert into public.release_note_acks(note_id, staff_id)
  select n.id, s.id from public.release_notes n where n.id = any(p_ids) and not n.deleted
  on conflict do nothing;
end $$;

create or replace function public.list_whats_new(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(krd_private.note_json(n, s) order by n.published_at desc) from (
    select * from public.release_notes where not deleted order by published_at desc limit 50) n), '[]'::jsonb);
end $$;

create or replace function public.publish_whats_new(p_token uuid, p_title text, p_points jsonb)
returns bigint language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_pts jsonb; v_id bigint;
begin
  if coalesce(trim(p_title),'') = '' then perform krd_private.err('Give the update a title.'); end if;
  select coalesce(jsonb_agg(left(trim(x), 300)), '[]'::jsonb) into v_pts
    from jsonb_array_elements_text(coalesce(p_points, '[]'::jsonb)) x where trim(x) <> '';
  if jsonb_array_length(v_pts) = 0 then perform krd_private.err('Add at least one point.'); end if;
  if jsonb_array_length(v_pts) > 25 then perform krd_private.err('Keep it to 25 points or fewer.'); end if;
  insert into public.release_notes(title, points, created_by) values (left(trim(p_title), 120), v_pts, s.id) returning id into v_id;
  insert into public.release_note_acks(note_id, staff_id) values (v_id, s.id) on conflict do nothing;  -- sender has seen it
  return v_id;
end $$;

create or replace function public.delete_whats_new(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.release_notes set deleted = true where id = p_id;
end $$;

-- ---------------------------------------------------------------------
--  PHONE NOTIFICATIONS (Web Push)
-- ---------------------------------------------------------------------
create or replace function public.push_config(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return jsonb_build_object(
    'ready', krd_private.setting('push_url') <> '' and krd_private.setting('vapid_public') <> '',
    'public_key', krd_private.setting('vapid_public'),
    'my_devices', (select count(*) from public.push_subscriptions where staff_id = s.id),
    'people_on', case when s.role = 'admin' then (select count(distinct ps.staff_id) from public.push_subscriptions ps join public.staff st on st.id = ps.staff_id where st.active) end,
    'people_total', case when s.role = 'admin' then (select count(*) from public.staff where active) end);
end $$;

-- Saves this phone for the signed-in person (a shared phone moves to whoever turned it on last)
create or replace function public.save_push_subscription(p_token uuid, p_endpoint text, p_p256dh text, p_auth text, p_device text default null)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  if coalesce(p_endpoint,'') !~ '^https://' or coalesce(p_p256dh,'') = '' or coalesce(p_auth,'') = '' then
    perform krd_private.err('This phone gave an invalid notification address.');
  end if;
  insert into public.push_subscriptions(staff_id, endpoint, p256dh, auth, device)
  values (s.id, p_endpoint, p_p256dh, p_auth, left(p_device, 200))
  on conflict (endpoint) do update set staff_id = excluded.staff_id, p256dh = excluded.p256dh, auth = excluded.auth,
                                       device = excluded.device, created_at = now();
end $$;

-- Turn off for this phone (also used when signing out). No session needed, so a
-- phone can always stop notifications for itself.
create or replace function public.remove_push_subscription(p_endpoint text)
returns void language sql security definer set search_path = public as $$
  delete from public.push_subscriptions where endpoint = p_endpoint
$$;

create or replace function public.push_test(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  if krd_private.setting('push_url') = '' then perform krd_private.err('Notifications are not set up yet — a manager needs to connect them in Settings.'); end if;
  if not exists(select 1 from public.push_subscriptions where staff_id = s.id) then perform krd_private.err('Turn on notifications on this phone first.'); end if;
  perform krd_private.push(array[s.id], '✅ Kippa Crew', 'Notifications are working on this phone.', '#/me', 'test');
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------
--  UNIFORM COLLECTIONS  (TRACKS -> Kippa Crew)
--  TRACKS tells Kippa Crew when a uniform order is dispatched to Kippa
--  Ring Depot. That makes a ticket for the managers/administrators. When
--  it arrives they tick it, and the person gets a "ready to collect"
--  notification. Kippa Crew never reads or writes TRACKS.
--  TRACKS proves who it is with the link key from Settings > TRACKS link.
--  TRACKS sends only: order number, person's name, depot, item count.
--  (No service numbers.) People are matched by name; when an office user
--  picks the person for a name that didn't match, it is remembered.
-- ---------------------------------------------------------------------
-- Service numbers are not used (TRACKS sends names only); remove them if an earlier version added them
alter table public.staff drop column if exists service_number;

create table if not exists public.uniform_orders (
  id             bigserial primary key,
  order_number   text not null,
  person_name    text not null default '',
  staff_id       uuid references public.staff(id) on delete set null,
  items          int,
  depot          text,
  status         text not null default 'in_transit' check (status in ('in_transit','arrived','collected','cancelled')),
  source         text not null default 'tracks' check (source in ('tracks','manual')),
  note           text,
  tracks_updates int not null default 1,
  created_by     uuid references public.staff(id) on delete set null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  arrived_at     timestamptz,
  arrived_by     uuid references public.staff(id) on delete set null,
  notified_at    timestamptz,
  reminded_at    timestamptz,
  reminders      int not null default 0,
  collected_at   timestamptz,
  collected_by   uuid references public.staff(id) on delete set null,
  collected_self boolean not null default false,
  tracks_done    boolean not null default false
);
create index if not exists uniform_orders_order_idx  on public.uniform_orders (upper(order_number));
create index if not exists uniform_orders_status_idx on public.uniform_orders (status);
create index if not exists uniform_orders_staff_idx  on public.uniform_orders (staff_id);
alter table public.uniform_orders enable row level security;
revoke all on public.uniform_orders from anon, authenticated;
do $$ begin execute 'revoke all on sequence public.uniform_orders_id_seq from anon, authenticated'; exception when others then null; end $$;

alter table public.uniform_orders drop column if exists service_number;

-- "This TRACKS name is this person" — saved when someone picks the person for a ticket
create table if not exists public.uniform_name_links (
  name_key   text primary key,
  staff_id   uuid not null references public.staff(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.uniform_name_links enable row level security;
revoke all on public.uniform_name_links from anon, authenticated;

insert into public.settings(key, value) values ('tracks_key', ''), ('tracks_last_seen', ''), ('tracks_last_event', '')
on conflict (key) do nothing;

-- "Quirk, Keith" / "keith  QUIRK" / "Keith Quirk (Driver)" -> "keith quirk"
create or replace function krd_private.norm_name(t text) returns text
language sql immutable as $$
  select trim(regexp_replace(lower(
           case when position(',' in x) > 0 then trim(split_part(x, ',', 2)) || ' ' || trim(split_part(x, ',', 1)) else x end),
         '\s+', ' ', 'g'))
    from (select trim(regexp_replace(coalesce(t, ''), '\([^)]*\)', '', 'g')) as x) s
$$;
drop function if exists krd_private.norm_sn(text);
drop function if exists krd_private.match_staff(text, text);

-- Finds the one Kippa Crew person this name belongs to: a name someone already
-- linked by hand first, then an exact name match (only if exactly one person has it)
create or replace function krd_private.match_staff(p_name text) returns uuid
language plpgsql stable security definer set search_path = public as $$
declare v_ids uuid[]; v_key text := krd_private.norm_name(p_name);
begin
  if v_key = '' then return null; end if;
  select array_agg(l.staff_id) into v_ids from public.uniform_name_links l join public.staff st on st.id = l.staff_id
   where l.name_key = v_key and st.active;
  if array_length(v_ids, 1) = 1 then return v_ids[1]; end if;
  select array_agg(id) into v_ids from public.staff where active and krd_private.norm_name(name) = v_key;
  if array_length(v_ids, 1) = 1 then return v_ids[1]; end if;
  return null;
end $$;

create or replace function krd_private.office_ids() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(id), '{}') from public.staff where active and role in ('admin','administrator')
$$;

create or replace function krd_private.uniform_json(u public.uniform_orders) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', u.id, 'order_number', u.order_number, 'person_name', u.person_name,
    'staff_id', u.staff_id, 'staff_name', (select name from public.staff where id = u.staff_id),
    'items', u.items, 'depot', u.depot, 'status', u.status, 'source', u.source, 'note', u.note,
    'tracks_updates', u.tracks_updates, 'created_at', u.created_at, 'updated_at', u.updated_at,
    'arrived_at', u.arrived_at, 'arrived_by_name', (select name from public.staff where id = u.arrived_by),
    'notified_at', u.notified_at, 'collected_at', u.collected_at,
    'collected_by_name', (select name from public.staff where id = u.collected_by), 'collected_self', u.collected_self,
    'tracks_done', u.tracks_done,
    'push_on', (u.staff_id is not null and exists(select 1 from public.push_subscriptions p where p.staff_id = u.staff_id)))
$$;

-- Tells the person their order is waiting (only if we know who they are)
create or replace function krd_private.uniform_notify(p_id bigint) returns boolean
language plpgsql security definer set search_path = public as $$
declare u public.uniform_orders;
begin
  select * into u from public.uniform_orders where id = p_id;
  if u.staff_id is null or u.status <> 'arrived' then return false; end if;
  perform krd_private.push(array[u.staff_id], '📦 Your uniform is ready to collect',
    'Order ' || u.order_number || ' has arrived at Kippa Ring Depot and is ready to pick up.', '#/my-uniforms', 'uni-' || u.id, false);
  update public.uniform_orders set notified_at = now() where id = p_id;
  return true;
end $$;

-- Links tickets nobody could be matched to (run after staff details change)
create or replace function krd_private.uniform_relink() returns void
language plpgsql security definer set search_path = public as $$
declare r record; v uuid;
begin
  for r in select id, person_name, status from public.uniform_orders
            where staff_id is null and status in ('in_transit','arrived') loop
    v := krd_private.match_staff(r.person_name);
    if v is not null then
      update public.uniform_orders set staff_id = v, updated_at = now() where id = r.id;
      if r.status = 'arrived' then perform krd_private.uniform_notify(r.id); end if;
    end if;
  end loop;
end $$;

-- ===== Called by TRACKS (no sign-in; the link key proves it is TRACKS) =====
-- p_service is accepted only so an older copy of TRACKS doesn't fail; it is ignored and never stored.
create or replace function public.tracks_inbound(p_key text, p_event text, p_order text,
  p_name text default null, p_service text default null, p_depot text default null, p_items int default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_key text := krd_private.setting('tracks_key'); u public.uniform_orders; v_staff uuid; v_new boolean := false;
        v_order text := left(trim(coalesce(p_order, '')), 40); v_name text := left(trim(coalesce(p_name, '')), 120);
begin
  if v_key = '' then perform krd_private.err('TRACKS_LINK_OFF'); end if;
  if p_key is null or length(p_key) <> length(v_key)
     or extensions.digest(p_key, 'sha256') <> extensions.digest(v_key, 'sha256') then
    perform krd_private.err('BAD_KEY');
  end if;
  if v_order = '' then perform krd_private.err('Order number is required.'); end if;
  if p_event not in ('dispatched', 'cancelled', 'ping') then perform krd_private.err('Unknown event.'); end if;
  update public.settings set value = now()::text where key = 'tracks_last_seen';
  update public.settings set value = p_event || ' ' || v_order where key = 'tracks_last_event';
  if p_event = 'ping' then return jsonb_build_object('ok', true, 'event', 'ping'); end if;

  if p_event = 'cancelled' then
    select * into u from public.uniform_orders
     where upper(order_number) = upper(v_order) and status in ('in_transit','arrived') order by id desc limit 1;
    if not found then return jsonb_build_object('ok', true, 'ticket', null); end if;
    update public.uniform_orders set status = 'cancelled', note = trim(coalesce(note, '') || ' Cancelled in TRACKS.'), updated_at = now()
     where id = u.id;
    perform krd_private.push(krd_private.office_ids(), '✖ Uniform order cancelled',
      'Order ' || u.order_number || ' for ' || coalesce(nullif(u.person_name, ''), 'a staff member') || ' was cancelled in TRACKS.', '#/uniforms', 'uni-' || u.id);
    return jsonb_build_object('ok', true, 'ticket', u.id, 'status', 'cancelled');
  end if;

  -- dispatched: update a ticket still on its way, otherwise start a new one (e.g. a backorder sent later)
  if (select count(*) from public.uniform_orders where created_at > now() - interval '1 day' and source = 'tracks') >= 500 then
    perform krd_private.err('Too many orders today.');
  end if;
  v_staff := krd_private.match_staff(v_name);
  select * into u from public.uniform_orders
   where upper(order_number) = upper(v_order) and status = 'in_transit' order by id desc limit 1;
  if found then
    update public.uniform_orders
       set person_name = coalesce(nullif(v_name, ''), person_name),
           staff_id = coalesce(staff_id, v_staff), items = coalesce(p_items, items), depot = coalesce(nullif(left(trim(p_depot), 80), ''), depot),
           tracks_updates = tracks_updates + 1, updated_at = now()
     where id = u.id returning * into u;
  else
    insert into public.uniform_orders(order_number, person_name, staff_id, items, depot, source)
    values (v_order, v_name, v_staff, p_items, nullif(left(trim(p_depot), 80), ''), 'tracks')
    returning * into u;
    v_new := true;
    perform krd_private.push(krd_private.office_ids(), '🚚 Uniform order on its way',
      'Order ' || u.order_number || ' for ' || coalesce(nullif(u.person_name, ''), 'a staff member') || '. Tick it off when it arrives.', '#/uniforms', 'uni-' || u.id);
  end if;
  return jsonb_build_object('ok', true, 'ticket', u.id, 'new', v_new, 'matched', u.staff_id is not null);
end $$;

-- ===== Managers & Administrators =====
create or replace function public.list_uniform_orders(p_token uuid, p_done boolean default false)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  return jsonb_build_object(
    'tickets', coalesce((select jsonb_agg(krd_private.uniform_json(u) order by
                   case u.status when 'arrived' then 1 when 'in_transit' then 2 else 3 end,
                   coalesce(u.collected_at, u.arrived_at, u.created_at) desc)
               from (select * from public.uniform_orders
                      where case when p_done then status in ('collected','cancelled') and updated_at > now() - interval '180 days'
                                 else status in ('in_transit','arrived') end
                      order by id desc limit 300) u), '[]'::jsonb),
    'open', (select count(*) from public.uniform_orders where status in ('in_transit','arrived')),
    'tracks_todo', (select count(*) from public.uniform_orders where status = 'collected' and not tracks_done),
    'linked', krd_private.setting('tracks_key') <> '',
    'last_seen', nullif(krd_private.setting('tracks_last_seen'), ''));
end $$;

create or replace function public.uniform_set_status(p_token uuid, p_id bigint, p_status text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); u public.uniform_orders; v_notified boolean := false;
begin
  select * into u from public.uniform_orders where id = p_id for update;
  if not found then perform krd_private.err('That ticket no longer exists.'); end if;
  if p_status = 'arrived' then
    if u.status not in ('in_transit','arrived','collected') then perform krd_private.err('That order was cancelled.'); end if;
    update public.uniform_orders set status = 'arrived', arrived_at = coalesce(case when u.status = 'in_transit' then now() end, arrived_at, now()),
           arrived_by = case when u.status = 'in_transit' then s.id else arrived_by end,
           collected_at = null, collected_by = null, collected_self = false, updated_at = now()
     where id = p_id;
    if u.status = 'in_transit' then v_notified := krd_private.uniform_notify(p_id); end if;
  elsif p_status = 'collected' then
    if u.status <> 'arrived' then perform krd_private.err('Tick it as arrived first.'); end if;
    update public.uniform_orders set status = 'collected', collected_at = now(), collected_by = s.id, collected_self = false, updated_at = now() where id = p_id;
  elsif p_status = 'in_transit' then   -- undo "arrived" (ticked by mistake)
    if u.status <> 'arrived' then perform krd_private.err('Only an arrived order can be put back to "on its way".'); end if;
    update public.uniform_orders set status = 'in_transit', arrived_at = null, arrived_by = null, notified_at = null, updated_at = now() where id = p_id;
  elsif p_status = 'cancelled' then
    update public.uniform_orders set status = 'cancelled', note = trim(coalesce(note, '') || ' Closed by ' || s.name || '.'), updated_at = now() where id = p_id;
  else perform krd_private.err('Unknown status.');
  end if;
  select * into u from public.uniform_orders where id = p_id;
  return krd_private.uniform_json(u) || jsonb_build_object('notified', v_notified);
end $$;

create or replace function public.uniform_link_person(p_token uuid, p_id bigint, p_staff_id uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); u public.uniform_orders; v_notified boolean := false;
begin
  if p_staff_id is not null and not exists(select 1 from public.staff where id = p_staff_id and active) then
    perform krd_private.err('That person is not in Kippa Crew.');
  end if;
  update public.uniform_orders set staff_id = p_staff_id, updated_at = now() where id = p_id returning * into u;
  if not found then perform krd_private.err('That ticket no longer exists.'); end if;
  -- remember it, so the next order from TRACKS with this name goes straight to them
  if u.source = 'tracks' and krd_private.norm_name(u.person_name) <> '' then
    if p_staff_id is null then
      delete from public.uniform_name_links where name_key = krd_private.norm_name(u.person_name);
    else
      insert into public.uniform_name_links(name_key, staff_id) values (krd_private.norm_name(u.person_name), p_staff_id)
      on conflict (name_key) do update set staff_id = excluded.staff_id, created_at = now();
      perform krd_private.uniform_relink();
    end if;
  end if;
  if u.status = 'arrived' and p_staff_id is not null then v_notified := krd_private.uniform_notify(p_id); end if;
  select * into u from public.uniform_orders where id = p_id;
  return krd_private.uniform_json(u) || jsonb_build_object('notified', v_notified);
end $$;

-- For when TRACKS couldn't send it (or for anything else coming to the depot for someone)
create or replace function public.uniform_add(p_token uuid, p_order text, p_staff_id uuid, p_name text default null, p_items int default null, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token); u public.uniform_orders; v_name text;
begin
  if coalesce(trim(p_order), '') = '' then perform krd_private.err('Order number is required.'); end if;
  if p_staff_id is null and coalesce(trim(p_name), '') = '' then perform krd_private.err('Choose who it is for.'); end if;
  if p_items is not null and (p_items < 0 or p_items > 999) then perform krd_private.err('Items must be 0 to 999.'); end if;
  if exists(select 1 from public.uniform_orders where upper(order_number) = upper(trim(p_order)) and status in ('in_transit','arrived')) then
    perform krd_private.err('There is already an open ticket for that order.');
  end if;
  v_name := coalesce((select name from public.staff where id = p_staff_id and active), trim(p_name));
  insert into public.uniform_orders(order_number, person_name, staff_id, items, source, note, created_by, tracks_updates)
  values (left(trim(p_order), 40), left(v_name, 120), p_staff_id, p_items, 'manual', nullif(left(trim(p_note), 300), ''), s.id, 0)
  returning * into u;
  return krd_private.uniform_json(u);
end $$;

create or replace function public.uniform_tracks_done(p_token uuid, p_ids bigint[], p_done boolean default true)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth_office(p_token);
begin
  update public.uniform_orders set tracks_done = coalesce(p_done, true) where id = any(p_ids) and status = 'collected';
end $$;

-- ===== The person the order is for =====
create or replace function public.my_uniform_orders(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'order_number', order_number, 'items', items, 'status', status,
                     'created_at', created_at, 'arrived_at', arrived_at, 'collected_at', collected_at)
                   order by case status when 'arrived' then 1 when 'in_transit' then 2 else 3 end, id desc)
            from public.uniform_orders
           where staff_id = s.id and (status in ('in_transit','arrived') or (status = 'collected' and collected_at > now() - interval '60 days'))), '[]'::jsonb);
end $$;

create or replace function public.uniform_got_it(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  update public.uniform_orders set status = 'collected', collected_at = now(), collected_by = s.id, collected_self = true, updated_at = now()
   where id = p_id and staff_id = s.id and status = 'arrived';
  if not found then perform krd_private.err('That order isn''t waiting for you.'); end if;
end $$;

-- ===== Settings > TRACKS link (Managers) =====
create or replace function public.tracks_link_info(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return jsonb_build_object('key', krd_private.setting('tracks_key'),
    'last_seen', nullif(krd_private.setting('tracks_last_seen'), ''), 'last_event', nullif(krd_private.setting('tracks_last_event'), ''),
    'unmatched', (select count(*) from public.uniform_orders where staff_id is null and status in ('in_transit','arrived')),
    'remembered', (select count(*) from public.uniform_name_links));
end $$;

create or replace function public.tracks_link_set(p_token uuid, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.settings set value = case when p_on then 'krd_' || encode(extensions.gen_random_bytes(24), 'hex') else '' end
   where key = 'tracks_key';
  return public.tracks_link_info(p_token);
end $$;

-- Reminds people about orders still waiting after 2 days (every 3 days, at most 3 times)
create or replace function krd_private.uniform_reminders() returns void
language plpgsql security definer set search_path = public as $$
declare r record;
begin
  for r in select * from public.uniform_orders
            where status = 'arrived' and staff_id is not null and reminders < 3
              and arrived_at < now() - interval '2 days'
              and (reminded_at is null or reminded_at < now() - interval '3 days') loop
    perform krd_private.push(array[r.staff_id], '📦 Reminder: uniform waiting',
      'Order ' || r.order_number || ' is still waiting for you at Kippa Ring Depot.', '#/my-uniforms', 'uni-' || r.id);
    update public.uniform_orders set reminded_at = now(), reminders = reminders + 1 where id = r.id;
  end loop;
end $$;

do $$ begin
  if exists(select 1 from pg_extension where extname = 'pg_cron') then
    execute $c$ select cron.schedule('krd-uniform-reminders', '0 23 * * *', 'select krd_private.uniform_reminders()') $c$;  -- 23:00 UTC = 9:00am Brisbane
  end if;
exception when others then raise notice 'Could not schedule uniform reminders: %', sqlerrm;
end $$;

-- ---------------------------------------------------------------------
--  SUGGESTION BOX (anonymous)
--  A suggestion is never linked to the person who sent it:
--   * no staff id, name or session is stored with it
--   * only the DATE is kept (no time), so it can't be matched to who was
--     using the app at that moment
--   * the daily limit lives in a separate table holding just
--     (person, date, count), with nothing that points to a suggestion
--   * managers are not sent a push the moment one arrives (that would
--     reveal the timing); they see a count in the app and the 7am email
--  Only Managers read them. They can reply and share the reply with the
--  crew ("You said, we did").
-- ---------------------------------------------------------------------
create table if not exists public.suggestions (
  id          bigserial primary key,
  body        text not null check (length(body) between 3 and 1000),
  category    text not null default 'other' check (category in ('stores','rosters','facilities','safety','communication','other')),
  created_on  date not null default (now() at time zone 'Australia/Brisbane')::date,
  status      text not null default 'new' check (status in ('new','seen','planned','done','not_doing')),
  reply       text,
  shared      boolean not null default false,
  replied_on  date
);
create index if not exists suggestions_status_idx on public.suggestions (status);
alter table public.suggestions enable row level security;
revoke all on public.suggestions from anon, authenticated;

create table if not exists public.suggestion_limits (
  staff_id uuid not null references public.staff(id) on delete cascade,
  day      date not null,
  n        int not null default 0,
  primary key (staff_id, day)
);
alter table public.suggestion_limits enable row level security;
revoke all on public.suggestion_limits from anon, authenticated;
do $$ begin
  execute 'revoke all on sequence public.suggestions_id_seq from anon, authenticated';
exception when others then null; end $$;

create or replace function public.send_suggestion(p_token uuid, p_body text, p_category text default 'other')
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
        v_day date := (now() at time zone 'Australia/Brisbane')::date; v_n int;
        v_body text := trim(regexp_replace(coalesce(p_body, ''), '\s+$', ''));
begin
  if length(v_body) < 3 then perform krd_private.err('Please write a little more.'); end if;
  if length(v_body) > 1000 then perform krd_private.err('Please keep it under 1000 characters.'); end if;
  if coalesce(p_category, 'other') not in ('stores','rosters','facilities','safety','communication','other') then
    perform krd_private.err('Unknown category.');
  end if;
  insert into public.suggestion_limits(staff_id, day, n) values (s.id, v_day, 1)
  on conflict (staff_id, day) do update set n = suggestion_limits.n + 1
  returning n into v_n;
  if v_n > 5 then perform krd_private.err('That''s 5 suggestions today — thanks! Please send more tomorrow.'); end if;
  delete from public.suggestion_limits where day < v_day - 1;   -- nothing kept longer than needed
  insert into public.suggestions(body, category) values (v_body, coalesce(p_category, 'other'));
  return jsonb_build_object('ok', true);   -- deliberately returns no id
end $$;

-- Replies the managers chose to share (everyone can read; still anonymous)
create or replace function public.shared_suggestions(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'body', body, 'category', category, 'status', status,
                     'reply', reply, 'created_on', created_on, 'replied_on', replied_on) order by replied_on desc nulls last, id desc)
            from (select * from public.suggestions where shared and coalesce(reply, '') <> ''
                   order by replied_on desc nulls last, id desc limit 100) x), '[]'::jsonb);
end $$;

create or replace function public.list_suggestions(p_token uuid, p_done boolean default false)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return jsonb_build_object(
    'items', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'body', body, 'category', category, 'status', status,
                         'reply', reply, 'shared', shared, 'created_on', created_on, 'replied_on', replied_on) order by id desc)
               from (select * from public.suggestions
                      where case when p_done then status in ('done','not_doing') else status in ('new','seen','planned') end
                      order by id desc limit 300) x), '[]'::jsonb),
    'new', (select count(*) from public.suggestions where status = 'new'),
    'open', (select count(*) from public.suggestions where status in ('new','seen','planned')));
end $$;

create or replace function public.update_suggestion(p_token uuid, p_id bigint, p_status text, p_reply text default null, p_shared boolean default false)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_reply text := nullif(left(trim(coalesce(p_reply, '')), 1000), '');
begin
  if p_status not in ('new','seen','planned','done','not_doing') then perform krd_private.err('Unknown status.'); end if;
  if coalesce(p_shared, false) and v_reply is null then perform krd_private.err('Write a reply before sharing it with the crew.'); end if;
  update public.suggestions
     set status = p_status, reply = v_reply, shared = coalesce(p_shared, false),
         replied_on = case when v_reply is distinct from reply then (now() at time zone 'Australia/Brisbane')::date else replied_on end
   where id = p_id;
  if not found then perform krd_private.err('That suggestion no longer exists.'); end if;
end $$;

-- Marks new ones as seen when a manager opens the box
create or replace function public.seen_suggestions(p_token uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.suggestions set status = 'seen' where status = 'new';
end $$;

create or replace function public.delete_suggestion(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  delete from public.suggestions where id = p_id;
end $$;

-- ---------------------------------------------------------------------
--  TOI ON DUTY  (card + "Call TOI" button for everyone)
--  Managers enter their shifts (later these can come from the roster app).
--  Shift types: Coverage, Test train, or anything else = "Audits / Routes".
--  A manager's phone number is only ever sent to the app while they are
--  on a shift right now.
-- ---------------------------------------------------------------------
alter table public.staff add column if not exists phone text;

create table if not exists public.toi_shifts (
  id         bigserial primary key,
  staff_id   uuid not null references public.staff(id) on delete cascade,
  starts_at  timestamptz not null,
  ends_at    timestamptz not null,
  kind       text not null default 'audits',
  note       text,
  source     text not null default 'manual' check (source in ('manual','roster')),
  created_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (ends_at - starts_at <= interval '24 hours')
);
create index if not exists toi_shifts_time_idx on public.toi_shifts (ends_at, starts_at);
alter table public.toi_shifts add column if not exists hidden boolean not null default false;
alter table public.toi_shifts drop constraint if exists toi_shifts_kind_check;
alter table public.toi_shifts add constraint toi_shifts_kind_check check (kind in ('coverage','test_train','assessment','audits','leave'));
create unique index if not exists toi_shifts_roster_uq on public.toi_shifts (staff_id, starts_at) where source = 'roster';
alter table public.toi_shifts enable row level security;
revoke all on public.toi_shifts from anon, authenticated;
do $$ begin execute 'revoke all on sequence public.toi_shifts_id_seq from anon, authenticated'; exception when others then null; end $$;

create or replace function krd_private.toi_kind_label(k text) returns text
language sql immutable as $$
  select case k when 'coverage' then 'Coverage' when 'test_train' then 'Test train' when 'assessment' then 'Assessment' when 'leave' then 'Annual Leave' else 'Audits / Routes' end
$$;

-- What the card shows (same answer for everyone)
create or replace function krd_private.toi_now() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'on', coalesce((select jsonb_agg(jsonb_build_object(
              'name', st.name, 'kind', t.kind, 'kind_label', krd_private.toi_kind_label(t.kind),
              'ends_at', t.ends_at, 'phone', nullif(regexp_replace(coalesce(st.phone, ''), '[^0-9+]', '', 'g'), '')) order by t.starts_at)
            from public.toi_shifts t join public.staff st on st.id = t.staff_id
           where st.active and st.role = 'admin' and not t.hidden and t.kind <> 'leave' and t.starts_at <= now() and t.ends_at > now()), '[]'::jsonb),
    'next', (select jsonb_build_object('name', st.name, 'starts_at', t.starts_at, 'kind_label', krd_private.toi_kind_label(t.kind))
               from public.toi_shifts t join public.staff st on st.id = t.staff_id
              where st.active and st.role = 'admin' and not t.hidden and t.kind <> 'leave' and t.starts_at > now()
                -- only today's or tomorrow's next shift is shown
                and t.starts_at < ((now() at time zone 'Australia/Brisbane')::date + 2) at time zone 'Australia/Brisbane'
              order by t.starts_at limit 1),
    'now', now())
$$;

create or replace function public.toi_status(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token);
begin
  return krd_private.toi_now();
end $$;

-- ===== Managers: My shifts =====
create or replace function public.my_shifts(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  delete from public.toi_shifts where ends_at < now() - interval '60 days';
  return jsonb_build_object(
    'shifts', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'starts_at', starts_at, 'ends_at', ends_at, 'kind', kind,
                  'kind_label', krd_private.toi_kind_label(kind), 'note', note, 'source', source,
                  'now', starts_at <= now() and ends_at > now()) order by starts_at)
              from public.toi_shifts where staff_id = s.id and not hidden and ends_at > now() - interval '1 day'), '[]'::jsonb),
    'phone', s.phone);
end $$;

create or replace function public.save_shift(p_token uuid, p_starts timestamptz, p_ends timestamptz, p_kind text, p_note text default null, p_id bigint default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v_id bigint;
begin
  if p_starts is null or p_ends is null then perform krd_private.err('Start and finish are required.'); end if;
  if p_ends <= p_starts then perform krd_private.err('The finish must be after the start.'); end if;
  if p_ends - p_starts > interval '24 hours' then perform krd_private.err('A shift can''t be longer than 24 hours.'); end if;
  if coalesce(p_kind, '') not in ('coverage','test_train','assessment','audits','leave') then perform krd_private.err('Choose the shift type.'); end if;
  if exists(select 1 from public.toi_shifts where staff_id = s.id and id is distinct from p_id and source = 'manual' and not hidden
             and starts_at < p_ends and ends_at > p_starts) then
    perform krd_private.err('That overlaps another of your shifts.');
  end if;
  -- what you enter by hand wins: roster shifts it overlaps are hidden
  update public.toi_shifts set hidden = true
   where staff_id = s.id and source = 'roster' and id is distinct from p_id and not hidden and starts_at < p_ends and ends_at > p_starts;
  if p_id is null then
    insert into public.toi_shifts(staff_id, starts_at, ends_at, kind, note) values (s.id, p_starts, p_ends, p_kind, nullif(left(trim(p_note), 200), ''))
    returning id into v_id;
  else
    update public.toi_shifts set starts_at = p_starts, ends_at = p_ends, kind = p_kind, note = nullif(left(trim(p_note), 200), ''), source = 'manual'
     where id = p_id and staff_id = s.id and not hidden returning id into v_id;
    if v_id is null then perform krd_private.err('That shift no longer exists.'); end if;
  end if;
  return jsonb_build_object('id', v_id);
end $$;

create or replace function public.delete_shift(p_token uuid, p_id bigint)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.toi_shifts set hidden = true where id = p_id and staff_id = s.id and source = 'roster';
  delete from public.toi_shifts where id = p_id and staff_id = s.id and source = 'manual';
end $$;

-- "Go off duty now": ends whatever shift I'm on
create or replace function public.end_shift_now(p_token uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  delete from public.toi_shifts where staff_id = s.id and source = 'manual' and kind <> 'leave' and starts_at > now() - interval '1 minute' and starts_at <= now() and ends_at > now();
  -- ending early makes it yours, so the next roster sync won't switch you back on
  update public.toi_shifts set ends_at = now(), source = 'manual' where staff_id = s.id and not hidden and kind <> 'leave' and starts_at <= now() and ends_at > now();
end $$;

create or replace function public.save_my_phone(p_token uuid, p_phone text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); v text := trim(coalesce(p_phone, ''));
begin
  if v <> '' and (v !~ '^[0-9+() -]{8,20}$' or length(regexp_replace(v, '[^0-9]', '', 'g')) < 8) then
    perform krd_private.err('That doesn''t look like a phone number.');
  end if;
  update public.staff set phone = nullif(v, '') where id = s.id;
end $$;

-- ---------------------------------------------------------------------
--  ROSTER LINK  (roster page -> Kippa Crew)
--  The SharePoint shift calendar sends one manager's upcoming shifts.
--  Rules: what you do by hand in Kippa Crew always wins over the roster.
--   * a roster shift you delete is hidden, and stays hidden on later syncs
--   * a roster shift you edit or end early becomes yours (manual)
--   * a roster shift that overlaps one of your manual shifts is skipped
-- ---------------------------------------------------------------------

insert into public.settings(key, value) values ('roster_key', ''), ('roster_staff_id', ''), ('roster_last_seen', ''), ('roster_last_count', '')
on conflict (key) do nothing;

create or replace function public.roster_inbound(p_key text, p_from date, p_to date, p_shifts jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare v_key text := krd_private.setting('roster_key'); v_staff uuid; x jsonb; v_s timestamptz; v_e timestamptz; v_k text;
        v_added int := 0; v_updated int := 0; v_skipped int := 0; v_removed int := 0; v_starts timestamptz[] := '{}';
begin
  if v_key = '' then perform krd_private.err('ROSTER_LINK_OFF'); end if;
  if p_key is null or length(p_key) <> length(v_key) or extensions.digest(p_key, 'sha256') <> extensions.digest(v_key, 'sha256') then
    perform krd_private.err('BAD_KEY');
  end if;
  select id into v_staff from public.staff where id::text = krd_private.setting('roster_staff_id') and active and role = 'admin';
  if v_staff is null then perform krd_private.err('The roster link is not tied to an active manager.'); end if;
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 45 then perform krd_private.err('Bad date range.'); end if;
  if jsonb_typeof(coalesce(p_shifts, '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_shifts, '[]'::jsonb)) > 100 then
    perform krd_private.err('Bad shift list.');
  end if;

  -- check every shift first, so a bad one changes nothing
  for x in select * from jsonb_array_elements(coalesce(p_shifts, '[]'::jsonb)) loop
    begin
      v_s := (x->>'start')::timestamptz; v_e := (x->>'end')::timestamptz;
    exception when others then perform krd_private.err('Bad shift time.'); end;
    if v_s is null or v_e is null or v_e <= v_s or v_e - v_s > interval '16 hours' then perform krd_private.err('Bad shift time.'); end if;
    if coalesce(x->>'kind', '') not in ('coverage','test_train','assessment','audits') then perform krd_private.err('Bad shift type.'); end if;
    v_starts := v_starts || v_s;
  end loop;

  -- roster shifts in the window that the roster no longer has (not ones already under way)
  delete from public.toi_shifts
   where staff_id = v_staff and source = 'roster'
     and (starts_at at time zone 'Australia/Brisbane')::date between p_from and p_to
     and starts_at > now()
     and not (starts_at = any(v_starts));
  get diagnostics v_removed = row_count;

  for x in select * from jsonb_array_elements(coalesce(p_shifts, '[]'::jsonb)) loop
    v_s := (x->>'start')::timestamptz; v_e := (x->>'end')::timestamptz; v_k := x->>'kind';
    if v_e <= now() then continue; end if;
    if exists(select 1 from public.toi_shifts where staff_id = v_staff and source = 'roster' and starts_at = v_s) then
      update public.toi_shifts set ends_at = v_e, kind = v_k
       where staff_id = v_staff and source = 'roster' and starts_at = v_s and not hidden
         and (ends_at, kind) is distinct from (v_e, v_k)
         and not exists(select 1 from public.toi_shifts m where m.staff_id = v_staff and m.source = 'manual' and not m.hidden
                         and m.starts_at < v_e and m.ends_at > v_s);
      if found then v_updated := v_updated + 1; end if;
    elsif exists(select 1 from public.toi_shifts m where m.staff_id = v_staff and not m.hidden and m.starts_at < v_e and m.ends_at > v_s) then
      v_skipped := v_skipped + 1;
    else
      insert into public.toi_shifts(staff_id, starts_at, ends_at, kind, source) values (v_staff, v_s, v_e, v_k, 'roster');
      v_added := v_added + 1;
    end if;
  end loop;

  update public.settings set value = now()::text where key = 'roster_last_seen';
  update public.settings set value = jsonb_array_length(coalesce(p_shifts, '[]'::jsonb))::text where key = 'roster_last_count';
  return jsonb_build_object('ok', true, 'added', v_added, 'updated', v_updated, 'removed', v_removed, 'skipped', v_skipped);
end $$;

create or replace function public.roster_link_info(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return jsonb_build_object('key', krd_private.setting('roster_key'),
    'mine', krd_private.setting('roster_staff_id') = s.id::text,
    'who', (select name from public.staff where id::text = krd_private.setting('roster_staff_id')),
    'last_seen', nullif(krd_private.setting('roster_last_seen'), ''),
    'last_count', nullif(krd_private.setting('roster_last_count'), ''));
end $$;

-- Turning it on ties the link to the manager who does it
create or replace function public.roster_link_set(p_token uuid, p_on boolean)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  update public.settings set value = case when p_on then 'krd_' || encode(extensions.gen_random_bytes(24), 'hex') else '' end where key = 'roster_key';
  update public.settings set value = case when p_on then s.id::text else '' end where key = 'roster_staff_id';
  if not p_on then delete from public.toi_shifts where source = 'roster' and starts_at > now(); end if;
  return public.roster_link_info(p_token);
end $$;

-- ---------------------------------------------------------------------
--  SECONDARY STORE (Manager only)
--  The extra stock kept behind the front-of-house store. Only a Manager can
--  see these levels or move stock: nothing here is in list_items, the item
--  lists staff see, stocktakes, reports or exports.
--  Moving stock FOH-ward adds a normal 'receive' line to the FOH history
--  ("From secondary store"), so the FOH numbers always add up.
-- ---------------------------------------------------------------------
create table if not exists public.secondary_stock (
  item_id    uuid primary key references public.items(id) on delete cascade,
  qty        int not null default 0 check (qty >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.secondary_log (
  id               bigserial primary key,
  item_id          uuid not null references public.items(id) on delete cascade,
  kind             text not null check (kind in ('receive','count','transfer')),
  secondary_change int not null,
  foh_change       int not null default 0,
  note             text,
  created_at       timestamptz not null default now()
);
create index if not exists secondary_log_idx on public.secondary_log (id desc);
do $$
declare t text;
begin
  foreach t in array array['secondary_stock','secondary_log'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from public', t);
    begin execute format('revoke all on public.%I from anon, authenticated', t); exception when undefined_object then null; end;
  end loop;
  begin execute 'revoke all on sequence public.secondary_log_id_seq from anon, authenticated'; exception when others then null; end;
end $$;

-- Every item with its secondary level, FOH level and par (Manager only)
create or replace function public.list_secondary(p_token uuid)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return coalesce((select jsonb_agg(jsonb_build_object(
      'id', i.id, 'name', i.name, 'category', i.category, 'unit', i.unit, 'code', i.code,
      'on_hand', i.on_hand, 'par', i.par, 'order_up_to', i.order_up_to,
      'low', (i.par > 0 and i.on_hand <= i.par), 'secondary', coalesce(ss.qty, 0),
      'need', case when i.par > 0 and i.on_hand <= i.par then krd_private.suggest_order(i) else 0 end,
      'img', (select ver from public.item_images where item_id = i.id))
      order by lower(i.category), lower(i.name))
    from public.items i left join public.secondary_stock ss on ss.item_id = i.id where i.active), '[]'::jsonb);
end $$;

-- Stock arriving into the secondary store: [{"item_id": "...", "qty": 24}]
create or replace function public.secondary_receive(p_token uuid, p_lines jsonb, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); l jsonb; v_qty int; v_n int := 0;
begin
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then perform krd_private.err('Nothing selected.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    v_qty := (l->>'qty')::int;
    continue when v_qty is null or v_qty = 0;
    if v_qty < 0 or v_qty > 100000 then perform krd_private.err('Invalid quantity.'); end if;
    perform 1 from public.items where id = (l->>'item_id')::uuid and active;
    if not found then perform krd_private.err('Item not found.'); end if;
    insert into public.secondary_stock(item_id, qty) values ((l->>'item_id')::uuid, v_qty)
      on conflict (item_id) do update set qty = public.secondary_stock.qty + v_qty, updated_at = now();
    insert into public.secondary_log(item_id, kind, secondary_change, note)
      values ((l->>'item_id')::uuid, 'receive', v_qty, nullif(left(trim(coalesce(p_note, '')), 200), ''));
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('lines', v_n);
end $$;

-- Counting the secondary store: sets the level to what you counted [{"item_id": "...", "counted": 12}]
create or replace function public.secondary_count(p_token uuid, p_lines jsonb, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); l jsonb; v_new int; v_old int; v_n int := 0;
begin
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then perform krd_private.err('Nothing to save.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    v_new := (l->>'counted')::int;
    continue when v_new is null;
    if v_new < 0 or v_new > 1000000 then perform krd_private.err('Invalid count.'); end if;
    perform 1 from public.items where id = (l->>'item_id')::uuid and active;
    if not found then perform krd_private.err('Item not found.'); end if;
    select qty into v_old from public.secondary_stock where item_id = (l->>'item_id')::uuid for update;
    v_old := coalesce(v_old, 0);
    continue when v_new = v_old;
    insert into public.secondary_stock(item_id, qty) values ((l->>'item_id')::uuid, v_new)
      on conflict (item_id) do update set qty = v_new, updated_at = now();
    insert into public.secondary_log(item_id, kind, secondary_change, note)
      values ((l->>'item_id')::uuid, 'count', v_new - v_old, coalesce(nullif(left(trim(coalesce(p_note, '')), 200), ''), 'Count'));
    v_n := v_n + 1;
  end loop;
  return jsonb_build_object('lines', v_n);
end $$;

-- Move stock from the secondary store to the front-of-house store [{"item_id": "...", "qty": 6}]
create or replace function public.secondary_transfer(p_token uuid, p_lines jsonb, p_note text default null)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true); l jsonb; v_qty int; v_have int; v_name text; v_n int := 0; v_units int := 0;
        v_note text := nullif(left(trim(coalesce(p_note, '')), 160), '');
begin
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) = 0 then perform krd_private.err('Nothing selected.'); end if;
  for l in select * from jsonb_array_elements(p_lines) loop
    v_qty := (l->>'qty')::int;
    continue when v_qty is null or v_qty = 0;
    if v_qty < 0 or v_qty > 100000 then perform krd_private.err('Invalid quantity.'); end if;
    select name into v_name from public.items where id = (l->>'item_id')::uuid and active for update;
    if v_name is null then perform krd_private.err('Item not found.'); end if;
    select qty into v_have from public.secondary_stock where item_id = (l->>'item_id')::uuid for update;
    v_have := coalesce(v_have, 0);
    if v_qty > v_have then perform krd_private.err(format('%s: only %s in the secondary store.', v_name, v_have)); end if;
    update public.secondary_stock set qty = qty - v_qty, updated_at = now() where item_id = (l->>'item_id')::uuid;
    update public.items set on_hand = on_hand + v_qty, updated_at = now() where id = (l->>'item_id')::uuid;
    insert into public.transactions(item_id, staff_id, kind, qty, note)
      values ((l->>'item_id')::uuid, s.id, 'receive', v_qty, 'From secondary store' || coalesce(' · ' || v_note, ''));
    insert into public.secondary_log(item_id, kind, secondary_change, foh_change, note)
      values ((l->>'item_id')::uuid, 'transfer', -v_qty, v_qty, v_note);
    v_n := v_n + 1; v_units := v_units + v_qty;
  end loop;
  perform krd_private.refresh_alerts();
  return jsonb_build_object('lines', v_n, 'units', v_units);
end $$;

create or replace function public.list_secondary_log(p_token uuid, p_limit int default 60)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare s public.staff := krd_private.auth(p_token, true);
begin
  return coalesce((select jsonb_agg(x order by x.id desc) from (
    select g.id, g.kind, g.secondary_change, g.foh_change, g.note, g.created_at, it.name as item, it.unit
      from public.secondary_log g join public.items it on it.id = g.item_id
     order by g.id desc limit least(greatest(coalesce(p_limit, 60), 1), 500)) x), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------------
--  PERMISSIONS: the app (anon key) may call only the public API functions.
-- ---------------------------------------------------------------------
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'krd_private' loop
    execute format('revoke all on function %s from public', f.sig);
  end loop;
  for f in select p.oid::regprocedure as sig, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any(array[
              'app_status','setup_first_admin','list_people','login','logout','logout_all','signout_person','me','heartbeat','change_my_pin',
              'list_items','take_items','my_history','undo_take',
              'admin_dashboard','save_item','archive_item','import_items','receive_stock','list_transactions',
              'tracks_pending','tracks_mark_entered',
              'start_stocktake','get_stocktake','save_count','complete_stocktake','cancel_stocktake','stocktake_report','list_stocktakes',
              'list_staff','save_staff','set_own_pin','reset_pin','staff_default_pin','get_settings','save_settings','send_test_email','email_status',
              'create_broadcast','add_broadcast_file','publish_broadcast','list_broadcasts','get_broadcast',
              'ack_broadcast','get_broadcast_file','broadcast_receipts','delete_broadcast',
              'list_board_categories','save_board_category','delete_board_category','list_board_posts','get_board_post','save_board_post',
              'delete_board_post','pin_board_post','resolve_board_post','like_board_post','add_board_comment','delete_board_comment','seen_board',
              'set_item_image','remove_item_image','item_images',
              'whats_new_pending','ack_whats_new','list_whats_new','publish_whats_new','delete_whats_new',
              'push_config','save_push_subscription','remove_push_subscription','push_test',
              'tracks_inbound','list_uniform_orders','uniform_set_status','uniform_link_person','uniform_add','uniform_tracks_done',
              'my_uniform_orders','uniform_got_it','tracks_link_info','tracks_link_set',
              'send_suggestion','shared_suggestions','list_suggestions','update_suggestion','seen_suggestions','delete_suggestion',
              'toi_status','my_shifts','save_shift','delete_shift','end_shift_now','save_my_phone',
              'roster_inbound','roster_link_info','roster_link_set',
              'list_secondary','secondary_receive','secondary_count','secondary_transfer','list_secondary_log']) loop
    begin
      execute format('grant execute on function %s to anon, authenticated', f.sig);
    exception when undefined_object then null; end;
  end loop;
end $$;

-- Shorter sign-ins: tighten any sessions that were issued under the old 120-day rule
update public.sessions se set expires_at = least(se.expires_at, now() + make_interval(days => krd_private.session_days(st.role)))
  from public.staff st where st.id = se.staff_id;

-- Done. 🎉
