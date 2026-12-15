-- =====================================================================
-- RN27 Gestión de Gasto - Base de datos para Supabase
-- Pega TODO este archivo en Supabase → SQL Editor → New query → Run
-- =====================================================================
create extension if not exists pgcrypto with schema extensions;

-- ---------- Tablas ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9_.-]{3,30}$'),
  name text not null check (char_length(name) between 1 and 60),
  role text not null default 'user' check (role in ('admin','user')),
  created timestamptz not null default now()
);

create table if not exists public.items (
  id uuid primary key default gen_random_uuid(),
  type text not null check (type in ('fijo','diario','ahorro')),
  descr text not null check (char_length(descr) between 1 and 120),
  amount numeric(14,2) not null check (amount > 0),
  date date not null,
  cat text not null check (char_length(cat) between 1 and 40),
  uid text not null,                       -- usuario que lo registró
  paid boolean not null default false,
  ts timestamptz not null default now()
);
create index if not exists items_date_idx on public.items(date);

alter table public.profiles enable row level security;
alter table public.items enable row level security;

-- ---------- Funciones auxiliares ----------
create or replace function public.is_member() returns boolean
language sql security definer stable set search_path = public as
$$ select exists(select 1 from public.profiles where id = auth.uid()) $$;

create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = public as
$$ select exists(select 1 from public.profiles where id = auth.uid() and role = 'admin') $$;

create or replace function public.my_username() returns text
language sql security definer stable set search_path = public as
$$ select username from public.profiles where id = auth.uid() $$;

-- ¿Falta crear el primer administrador?
create or replace function public.needs_setup() returns boolean
language sql security definer stable set search_path = public as
$$ select not exists(select 1 from public.profiles) $$;

-- El primer usuario que se registra se convierte en administrador (solo una vez)
create or replace function public.claim_admin(p_username text, p_name text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Sin sesión'; end if;
  if exists(select 1 from public.profiles) then raise exception 'La app ya fue configurada'; end if;
  insert into public.profiles(id, username, name, role)
  values (auth.uid(), lower(trim(p_username)), trim(p_name), 'admin');
end $$;

-- El administrador da acceso a un usuario recién creado
create or replace function public.add_profile(p_id uuid, p_username text, p_name text, p_role text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Solo el administrador'; end if;
  if not exists(select 1 from auth.users where id = p_id) then raise exception 'Usuario no encontrado'; end if;
  insert into public.profiles(id, username, name, role)
  values (p_id, lower(trim(p_username)), trim(p_name), case when p_role = 'admin' then 'admin' else 'user' end);
end $$;

-- El administrador elimina un usuario (sus registros se conservan)
create or replace function public.delete_user(p_username text) returns void
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not public.is_admin() then raise exception 'Solo el administrador'; end if;
  select id into v_id from public.profiles where username = lower(p_username);
  if v_id is null then raise exception 'Usuario no existe'; end if;
  if v_id = auth.uid() then raise exception 'No puedes eliminar tu propia cuenta'; end if;
  delete from auth.users where id = v_id;
end $$;

-- El administrador cambia la contraseña de cualquier usuario
create or replace function public.admin_set_password(p_username text, p_password text) returns void
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not public.is_admin() then raise exception 'Solo el administrador'; end if;
  if p_password is null or char_length(p_password) < 6 then raise exception 'La contraseña debe tener mínimo 6 caracteres'; end if;
  select id into v_id from public.profiles where username = lower(p_username);
  if v_id is null then raise exception 'Usuario no existe'; end if;
  update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  if v_id <> auth.uid() then delete from auth.sessions where user_id = v_id; end if;
end $$;

-- Permisos de las funciones
revoke all on function public.needs_setup(), public.claim_admin(text,text), public.add_profile(uuid,text,text,text),
  public.delete_user(text), public.admin_set_password(text,text) from public, anon;
grant execute on function public.needs_setup() to anon, authenticated;
grant execute on function public.claim_admin(text,text), public.add_profile(uuid,text,text,text),
  public.delete_user(text), public.admin_set_password(text,text) to authenticated;

-- ---------- Políticas de seguridad (RLS) ----------
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (public.is_member());

drop policy if exists items_read on public.items;
create policy items_read on public.items for select to authenticated using (public.is_member());

drop policy if exists items_ins on public.items;
create policy items_ins on public.items for insert to authenticated
  with check (public.is_member() and uid = public.my_username());

drop policy if exists items_upd on public.items;
create policy items_upd on public.items for update to authenticated
  using (public.is_member()) with check (public.is_member());

drop policy if exists items_del on public.items;
create policy items_del on public.items for delete to authenticated
  using (public.is_admin() or uid = public.my_username());

-- Solo se puede editar la casilla "pagado"; nadie toca profiles directamente
revoke update on public.items from anon, authenticated;
grant update (paid) on public.items to authenticated;
revoke insert, update, delete on public.profiles from anon, authenticated;
revoke all on public.items, public.profiles from anon;
