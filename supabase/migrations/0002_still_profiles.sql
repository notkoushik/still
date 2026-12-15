-- Multi-user profile table for Still (zero SECURITY DEFINER triggers needed)

create table if not exists public.still_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade default auth.uid(),
  display_name text not null default '' check (char_length(display_name) <= 50),
  role_title text not null default '' check (char_length(role_title) <= 60),
  daily_goal_minutes integer not null default 120 check (daily_goal_minutes between 15 and 720),
  avatar_color bigint not null default 4281105381,
  updated_at timestamptz not null default now()
);

revoke all on public.still_profiles from public, anon;
grant select, insert, update, delete on public.still_profiles to authenticated;

alter table public.still_profiles enable row level security;
alter table public.still_profiles force row level security;

create policy "still_profiles_select_own"
  on public.still_profiles for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "still_profiles_insert_own"
  on public.still_profiles for insert to authenticated
  with check ((select auth.uid()) = user_id);

create policy "still_profiles_update_own"
  on public.still_profiles for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "still_profiles_delete_own"
  on public.still_profiles for delete to authenticated
  using ((select auth.uid()) = user_id);
