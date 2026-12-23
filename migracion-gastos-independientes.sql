-- =====================================================================
-- RN27 - MIGRACIÓN: cada usuario ve y maneja solo SUS gastos
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → New query → Run
-- =====================================================================
drop policy if exists items_read on public.items;
create policy items_read on public.items for select to authenticated
  using (uid = public.my_username());

drop policy if exists items_upd on public.items;
create policy items_upd on public.items for update to authenticated
  using (uid = public.my_username()) with check (uid = public.my_username());

drop policy if exists items_del on public.items;
create policy items_del on public.items for delete to authenticated
  using (uid = public.my_username());

notify pgrst, 'reload schema';
