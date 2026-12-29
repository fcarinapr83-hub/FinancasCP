-- Finanças Organizadas 2027: estrutura inicial para sincronização Supabase
-- Cria um projeto Supabase, abre SQL Editor e executa este script.
-- Para um uso familiar, cria uma conta de utilizador para cada pessoa e adiciona
-- ambos ao mesmo household_id. A política abaixo é um ponto de partida simples:
-- restringe os registos aos membros autenticados do mesmo agregado.

create extension if not exists pgcrypto;

create table if not exists public.households (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Família',
  created_at timestamptz not null default now()
);

create table if not exists public.household_members (
  household_id uuid not null references public.households(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  primary key (household_id, user_id)
);

create table if not exists public.finance_records (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  record_type text not null check (record_type in ('movement','credit','saving')),
  payload jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.households enable row level security;
alter table public.household_members enable row level security;
alter table public.finance_records enable row level security;

create or replace function public.is_household_member(hid uuid)
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.household_members hm
    where hm.household_id = hid and hm.user_id = auth.uid()
  );
$$;

create policy "Members can view own household memberships"
on public.household_members for select
using (user_id = auth.uid() or public.is_household_member(household_id));

create policy "Members can view household"
on public.households for select
using (public.is_household_member(id));

create policy "Members can manage household records"
on public.finance_records for all
using (public.is_household_member(household_id))
with check (public.is_household_member(household_id));

-- Depois de criar o agregado e os dois utilizadores, inserir as duas associações:
-- insert into public.households (name) values ('Família');
-- insert into public.household_members (household_id, user_id)
-- values ('UUID_DO_AGREGADO', 'UUID_UTILIZADOR_CARINA'),
--        ('UUID_DO_AGREGADO', 'UUID_UTILIZADOR_NUNO');
