-- Still offline-first Postgres schema for Supabase
-- Safe to run cleanly via SQL Editor or `supabase db push`.

create extension if not exists pgcrypto;

-- 1. Topics -------------------------------------------------------------------
create table if not exists public.still_topics (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  client_key text not null,
  name text not null check (char_length(name) between 1 and 40),
  kind text not null check (kind in ('study', 'work')),
  color bigint not null,
  goal_minutes integer not null default 0 check (goal_minutes >= 0),
  archived boolean not null default false,
  pinned boolean not null default false,
  created_at_ms bigint not null,
  updated_at timestamptz not null default now(),
  constraint still_topics_user_client_key_uniq unique (user_id, client_key)
);

create index if not exists still_topics_user_id_idx
  on public.still_topics (user_id, archived, pinned);

-- 2. Sessions -----------------------------------------------------------------
create table if not exists public.still_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  client_key text not null,
  topic_client_key text,
  kind text not null check (kind in ('study', 'work')),
  title text not null default '',
  next_step text not null default '',
  start_ms bigint not null check (start_ms > 0),
  end_ms bigint check (end_ms is null or end_ms > start_ms),
  focus smallint check (focus is null or focus between 1 and 3),
  mode text not null default 'stopwatch' check (mode in ('stopwatch', 'countdown', 'pomodoro')),
  target_ms bigint check (target_ms is null or target_ms > 0),
  break_ms bigint check (break_ms is null or break_ms > 0),
  is_break boolean not null default false,
  is_manual boolean not null default false,
  screen_ms bigint check (screen_ms is null or screen_ms >= 0),
  unlocks integer check (unlocks is null or unlocks >= 0),
  accumulated_ms bigint not null default 0 check (accumulated_ms >= 0),
  segments jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now(),
  constraint still_sessions_user_client_key_uniq unique (user_id, client_key)
);

create index if not exists still_sessions_user_start_idx
  on public.still_sessions (user_id, start_ms desc);

-- 3. Aggregated daily + 24h screen time -------------------------------------
create table if not exists public.still_screen_days (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  date_key text not null check (date_key ~ '^\d{4}-\d{2}-\d{2}$'),
  total_ms bigint not null default 0 check (total_ms >= 0),
  productive_ms bigint not null default 0 check (productive_ms >= 0),
  distraction_ms bigint not null default 0 check (distraction_ms >= 0),
  neutral_ms bigint not null default 0 check (neutral_ms >= 0),
  unlocks integer not null default 0 check (unlocks >= 0),
  longest_idle_ms bigint not null default 0 check (longest_idle_ms >= 0),
  hourly_ms bigint[] not null default '{}'::bigint[],
  synced_at_ms bigint not null default 0 check (synced_at_ms >= 0),
  updated_at timestamptz not null default now(),
  constraint still_screen_days_user_date_uniq unique (user_id, date_key)
);

create index if not exists still_screen_days_user_date_idx
  on public.still_screen_days (user_id, date_key desc);

-- Least-privilege grants (authenticated users only; anon denied)
revoke all on public.still_topics from public, anon;
revoke all on public.still_sessions from public, anon;
revoke all on public.still_screen_days from public, anon;

grant select, insert, update, delete on public.still_topics to authenticated;
grant select, insert, update, delete on public.still_sessions to authenticated;
grant select, insert, update, delete on public.still_screen_days to authenticated;

-- Strict Row Level Security ---------------------------------------------------
alter table public.still_topics enable row level security;
alter table public.still_topics force row level security;

alter table public.still_sessions enable row level security;
alter table public.still_sessions force row level security;

alter table public.still_screen_days enable row level security;
alter table public.still_screen_days force row level security;

-- still_topics policies
create policy "still_topics_select_own"
  on public.still_topics for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "still_topics_insert_own"
  on public.still_topics for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "still_topics_update_own"
  on public.still_topics for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "still_topics_delete_own"
  on public.still_topics for delete to authenticated
  using ((select auth.uid()) = user_id);

-- still_sessions policies
create policy "still_sessions_select_own"
  on public.still_sessions for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "still_sessions_insert_own"
  on public.still_sessions for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "still_sessions_update_own"
  on public.still_sessions for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "still_sessions_delete_own"
  on public.still_sessions for delete to authenticated
  using ((select auth.uid()) = user_id);

-- still_screen_days policies
create policy "still_screen_days_select_own"
  on public.still_screen_days for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "still_screen_days_insert_own"
  on public.still_screen_days for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "still_screen_days_update_own"
  on public.still_screen_days for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "still_screen_days_delete_own"
  on public.still_screen_days for delete to authenticated
  using ((select auth.uid()) = user_id);
