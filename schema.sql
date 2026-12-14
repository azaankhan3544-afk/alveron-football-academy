-- Run this in the Supabase SQL Editor after creating your project.
-- Invite users from the Supabase dashboard; do not enable public sign-ups.

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role text not null check (role in ('admin','coach','parent','player')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create or replace function public.current_user_role()
returns text language sql stable security definer
set search_path = public
as $$
  select role from public.profiles where id = auth.uid()
$$;

create policy "Users can read own profile"
on public.profiles for select
to authenticated
using (id = auth.uid() or public.current_user_role() = 'admin');

create policy "Admins can manage profiles"
on public.profiles for all
to authenticated
using (public.current_user_role() = 'admin')
with check (public.current_user_role() = 'admin');

create table public.players (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  date_of_birth date,
  position text,
  guardian_name text not null,
  guardian_email text not null,
  guardian_user_id uuid references public.profiles(id),
  assigned_coach_id uuid references public.profiles(id),
  consent_confirmed boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.players enable row level security;

create policy "Admins manage all players"
on public.players for all to authenticated
using (public.current_user_role() = 'admin')
with check (public.current_user_role() = 'admin');

create policy "Assigned coaches view players"
on public.players for select to authenticated
using (assigned_coach_id = auth.uid() and public.current_user_role() = 'coach');

create policy "Guardians view linked player"
on public.players for select to authenticated
using (guardian_user_id = auth.uid() and public.current_user_role() = 'parent');

-- No public insert policy: player registration must go through a reviewed,
-- server-side workflow that verifies guardian consent and validates fields.
-- Never put a Supabase service-role key in browser code.
