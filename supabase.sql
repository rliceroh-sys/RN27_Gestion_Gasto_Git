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
  created timestamptz not null default now(),
  temp_password text                          -- clave temporal, solo visible para el administrador
);
alter table public.profiles add column if not exists temp_password text;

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
drop function if exists public.add_profile(uuid, text, text, text);
create or replace function public.add_profile(p_id uuid, p_username text, p_name text, p_role text, p_temp text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Solo el administrador'; end if;
  if not exists(select 1 from auth.users where id = p_id) then raise exception 'Usuario no encontrado'; end if;
  insert into public.profiles(id, username, name, role, temp_password)
  values (p_id, lower(trim(p_username)), trim(p_name), case when p_role = 'admin' then 'admin' else 'user' end, p_temp);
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
  perform set_config('rn27.admin_reset', '1', true);   -- avisa al disparador que es un cambio del administrador
  update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')), updated_at = now() where id = v_id;
  perform set_config('rn27.admin_reset', '', true);
  update public.profiles set temp_password = p_password where id = v_id;
  if v_id <> auth.uid() then delete from auth.sessions where user_id = v_id; end if;
end $$;

-- El administrador consulta las claves temporales vigentes
create or replace function public.admin_temp_passwords() returns table(username text, temp_password text)
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Solo el administrador'; end if;
  return query select p.username, p.temp_password from public.profiles p where p.temp_password is not null;
end $$;

-- Cuando la persona cambia su propia contraseña, la clave temporal se borra sola
create or replace function public.clear_temp_on_pw_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.encrypted_password is distinct from old.encrypted_password
     and coalesce(current_setting('rn27.admin_reset', true), '') <> '1' then
    update public.profiles set temp_password = null where id = new.id;
  end if;
  return new;
exception when others then
  return new;
end $$;
drop trigger if exists rn27_clear_temp on auth.users;
create trigger rn27_clear_temp after update of encrypted_password on auth.users
  for each row execute function public.clear_temp_on_pw_change();

-- Permisos de las funciones
revoke all on function public.needs_setup(), public.claim_admin(text,text), public.add_profile(uuid,text,text,text,text),
  public.delete_user(text), public.admin_set_password(text,text), public.admin_temp_passwords() from public, anon;
grant execute on function public.needs_setup() to anon, authenticated;
grant execute on function public.claim_admin(text,text), public.add_profile(uuid,text,text,text,text),
  public.delete_user(text), public.admin_set_password(text,text), public.admin_temp_passwords() to authenticated;

-- ---------- Políticas de seguridad (RLS) ----------
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using (public.is_member());

drop policy if exists items_read on public.items;
create policy items_read on public.items for select to authenticated using (uid = public.my_username());

drop policy if exists items_ins on public.items;
create policy items_ins on public.items for insert to authenticated
  with check (public.is_member() and uid = public.my_username());

drop policy if exists items_upd on public.items;
create policy items_upd on public.items for update to authenticated
  using (uid = public.my_username()) with check (uid = public.my_username());

drop policy if exists items_del on public.items;
create policy items_del on public.items for delete to authenticated
  using (uid = public.my_username());

-- Solo se puede editar la casilla "pagado"; nadie toca profiles directamente
revoke update on public.items from anon, authenticated;
grant update (paid) on public.items to authenticated;
revoke insert, update, delete on public.profiles from anon, authenticated;
revoke all on public.items, public.profiles from anon;

-- ---------- Permisos de acceso (necesarios en proyectos nuevos de Supabase) ----------
grant usage on schema public to anon, authenticated;
-- profiles: se puede leer todo MENOS temp_password (solo el administrador la ve, por función)
revoke select on public.profiles from authenticated;
grant select (id, username, name, role, created) on public.profiles to authenticated;
grant select, insert, delete on public.items to authenticated;
grant update (paid) on public.items to authenticated;

notify pgrst, 'reload schema';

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
