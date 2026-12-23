-- =====================================================================
-- RN27 - MIGRACIÓN: salario mensual
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → New query → Run
-- =====================================================================
-- ---------- Salario mensual de cada usuario ----------
create table if not exists public.salaries (
  uid text not null,                                              -- usuario dueño del salario
  month text not null check (month ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'), -- mes en formato AAAA-MM
  amount numeric(14,2) not null check (amount >= 0),
  updated timestamptz not null default now(),
  primary key (uid, month)
);
alter table public.salaries enable row level security;

drop policy if exists salaries_own on public.salaries;
create policy salaries_own on public.salaries for all to authenticated
  using (uid = public.my_username()) with check (uid = public.my_username());

grant select, insert, update, delete on public.salaries to authenticated;
notify pgrst, 'reload schema';
