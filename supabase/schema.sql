-- =====================================================================
--  Consumo de cocina · Base de datos (Supabase / PostgreSQL)
--  Pega TODO este archivo en Supabase → SQL Editor → New query → Run.
--  Se puede ejecutar más de una vez sin romper nada.
-- =====================================================================

-- ---------- 1. Perfiles: quién es cada usuario y qué puede hacer ----------
-- rol:
--   'pendiente' → cuenta creada pero sin acceso (valor por defecto, por seguridad)
--   'cocina'    → registra consumos y ve los reportes
--   'jefe'      → ve los reportes, también puede registrar, editar y borrar todo
create table if not exists public.perfiles (
  id      uuid primary key references auth.users (id) on delete cascade,
  email   text,
  nombre  text not null default '',
  rol     text not null default 'pendiente'
          check (rol in ('pendiente', 'cocina', 'jefe')),
  creado  timestamptz not null default now()
);

-- Crea el perfil automáticamente cuando se agrega un usuario nuevo.
create or replace function public.crear_perfil()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.perfiles (id, email, nombre)
  values (new.id, new.email, split_part(coalesce(new.email, ''), '@', 1))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists al_crear_usuario on auth.users;
create trigger al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil();

-- Perfiles para usuarios que ya existían antes de correr este archivo.
insert into public.perfiles (id, email, nombre)
select id, email, split_part(coalesce(email, ''), '@', 1)
from auth.users
on conflict (id) do nothing;

-- Rol del usuario conectado (se usa en las reglas de seguridad).
create or replace function public.mi_rol()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select rol from public.perfiles where id = auth.uid()
$$;

-- ---------- 2. Registros de consumo ----------
create table if not exists public.registros (
  id           uuid primary key default gen_random_uuid(),
  fecha        date not null default current_date,
  insumo       text not null check (char_length(btrim(insumo)) between 1 and 80),
  insumo_key   text not null,
  tipo         text not null check (tipo in (
                 'Proteína', 'Verdura y fruta', 'Legumbre y grano', 'Lácteo y huevo',
                 'Abarrote seco', 'Aceite y condimento', 'Pan y masa', 'Bebida', 'Otro')),
  dieta        text not null check (dieta in ('vegano', 'vegetariano', 'normal')),
  cantidad     numeric(12, 3) not null check (cantidad > 0 and cantidad <= 100000),
  unidad       text not null check (unidad in ('kg', 'g', 'un', 'L', 'ml')),
  -- Cantidad convertida a la unidad base (g → kg, ml → L). La calcula la base de datos.
  base         numeric(16, 6) generated always as (
                 case when unidad in ('g', 'ml') then cantidad / 1000 else cantidad end
               ) stored,
  base_u       text generated always as (
                 case when unidad in ('kg', 'g') then 'kg'
                      when unidad in ('L', 'ml') then 'L'
                      else 'un' end
               ) stored,
  nota         text not null default '' check (char_length(nota) <= 200),
  responsable  text not null default '' check (char_length(responsable) <= 60),
  autor        uuid references auth.users (id) on delete set null default auth.uid(),
  creado       timestamptz not null default now(),
  editado      timestamptz
);

create index if not exists registros_fecha_idx on public.registros (fecha);

-- ---------- 3. Seguridad (Row Level Security) ----------
alter table public.perfiles  enable row level security;
alter table public.registros enable row level security;

-- Perfiles: cada uno ve el suyo; el jefe ve todos. Nadie los cambia desde la app.
drop policy if exists perfiles_ver on public.perfiles;
create policy perfiles_ver on public.perfiles
  for select to authenticated
  using (id = auth.uid() or public.mi_rol() = 'jefe');

-- Registros: ver → cocina y jefe.
drop policy if exists registros_ver on public.registros;
create policy registros_ver on public.registros
  for select to authenticated
  using (public.mi_rol() in ('cocina', 'jefe'));

-- Registrar → cocina y jefe, siempre a su propio nombre.
drop policy if exists registros_crear on public.registros;
create policy registros_crear on public.registros
  for insert to authenticated
  with check (public.mi_rol() in ('cocina', 'jefe') and autor = auth.uid());

-- Editar → quien lo registró, o el jefe.
drop policy if exists registros_editar on public.registros;
create policy registros_editar on public.registros
  for update to authenticated
  using (public.mi_rol() = 'jefe' or (public.mi_rol() = 'cocina' and autor = auth.uid()))
  with check (public.mi_rol() = 'jefe' or (public.mi_rol() = 'cocina' and autor = auth.uid()));

-- Borrar → quien lo registró, o el jefe.
drop policy if exists registros_borrar on public.registros;
create policy registros_borrar on public.registros
  for delete to authenticated
  using (public.mi_rol() = 'jefe' or (public.mi_rol() = 'cocina' and autor = auth.uid()));

-- Usuarios sin sesión: sin acceso a nada.
revoke all on public.registros, public.perfiles from anon;
grant select, insert, update, delete on public.registros to authenticated;
grant select on public.perfiles to authenticated;
-- El campo autor y la fecha de creación no se pueden cambiar al editar.
revoke update on public.registros from authenticated;
grant update (fecha, insumo, insumo_key, tipo, dieta, cantidad, unidad, nota, responsable, editado)
  on public.registros to authenticated;

-- ---------- 4. Tiempo real: el jefe ve los registros nuevos al instante ----------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (
       select 1 from pg_publication_tables
       where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'registros')
  then
    alter publication supabase_realtime add table public.registros;
  end if;
end $$;
