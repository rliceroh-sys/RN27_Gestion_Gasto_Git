-- =====================================================================
-- RN27 - MIGRACIÓN: clave temporal visible para el administrador
-- Ejecuta este archivo UNA vez en Supabase → SQL Editor → New query → Run
-- =====================================================================
alter table public.profiles add column if not exists temp_password text;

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

-- Permisos
revoke all on function public.add_profile(uuid,text,text,text,text), public.admin_set_password(text,text),
  public.admin_temp_passwords() from public, anon;
grant execute on function public.add_profile(uuid,text,text,text,text), public.admin_set_password(text,text),
  public.admin_temp_passwords() to authenticated;

revoke select on public.profiles from authenticated;
grant select (id, username, name, role, created) on public.profiles to authenticated;

notify pgrst, 'reload schema';
