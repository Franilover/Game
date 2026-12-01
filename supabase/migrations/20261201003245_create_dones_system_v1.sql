-- Garlia: base del sistema de Dones. Catálogo global y progreso por personaje jugable.
-- No inserta dones ni categorías de lore; solo registra los cuatro tipos ya aprobados.

create table if not exists public.personajes_instancias (
    id uuid primary key,
    propietario_id uuid not null default auth.uid() references auth.users(id) on delete restrict,
    nombre text not null default '',
    especie_id text,
    creado_en timestamptz not null default now(),
    actualizado_en timestamptz not null default now(),
    constraint personajes_instancias_nombre_len check (char_length(nombre) <= 80)
);

create table if not exists public.dones_tipos (
    id text primary key,
    nombre text not null,
    orden smallint not null unique,
    activo boolean not null default true
);

insert into public.dones_tipos (id, nombre, orden)
values
    ('elementales', 'Elementales', 1),
    ('oris', 'Oris', 2),
    ('vacio', 'Vacío', 3),
    ('pactos', 'Pactos', 4)
on conflict (id) do update
set nombre = excluded.nombre, orden = excluded.orden;

create table if not exists public.dones_categorias (
    id uuid primary key default gen_random_uuid(),
    tipo_id text not null references public.dones_tipos(id) on delete restrict,
    clave text not null,
    nombre text not null,
    referencia_tipo text not null default 'propia'
        check (referencia_tipo in ('elemento', 'oris', 'propia')),
    referencia_id text,
    orden integer not null default 0,
    activo boolean not null default true,
    creado_en timestamptz not null default now(),
    actualizado_en timestamptz not null default now(),
    unique (tipo_id, clave),
    unique (id, tipo_id)
);

create table if not exists public.dones_catalogo (
    id uuid primary key default gen_random_uuid(),
    clave text not null unique,
    categoria_id uuid not null references public.dones_categorias(id) on delete restrict,
    nombre text not null,
    descripcion text not null default '',
    icono text,
    estado text not null default 'borrador'
        check (estado in ('borrador', 'validado', 'publicado', 'deshabilitado', 'archivado')),
    visibilidad text not null default 'publica'
        check (visibilidad in ('publica', 'descubrible', 'oculta')),
    visibilidad_requisitos text not null default 'publicos'
        check (visibilidad_requisitos in ('publicos', 'parciales', 'privados')),
    version_definicion integer not null default 1 check (version_definicion > 0),
    modalidad text not null default 'instantanea'
        check (modalidad in ('instantanea', 'dirigida', 'direccional', 'area', 'canalizada', 'preparada')),
    activacion jsonb not null default '{}'::jsonb,
    coste jsonb not null default '{}'::jsonb,
    condiciones jsonb not null default '{}'::jsonb,
    objetivos jsonb not null default '{}'::jsonb,
    interrupciones jsonb not null default '{}'::jsonb,
    persistencia jsonb not null default '{}'::jsonb,
    requisitos_aprendizaje jsonb not null default '{}'::jsonb,
    comportamiento_especial text,
    creado_por uuid references auth.users(id) on delete set null,
    actualizado_por uuid references auth.users(id) on delete set null,
    creado_en timestamptz not null default now(),
    actualizado_en timestamptz not null default now()
);

create table if not exists public.dones_efectos_registro (
    clave text primary key,
    familia text not null,
    nombre text not null,
    descripcion text not null default '',
    esquema_parametros jsonb not null default '{}'::jsonb,
    version_contrato integer not null default 1 check (version_contrato > 0),
    activo boolean not null default true,
    creado_en timestamptz not null default now(),
    actualizado_en timestamptz not null default now()
);

create table if not exists public.dones_composicion (
    id uuid primary key default gen_random_uuid(),
    don_id uuid not null references public.dones_catalogo(id) on delete cascade,
    efecto_clave text not null references public.dones_efectos_registro(clave) on delete restrict,
    orden smallint not null default 0,
    parametros jsonb not null default '{}'::jsonb,
    objetivo jsonb not null default '{}'::jsonb,
    duracion jsonb not null default '{}'::jsonb,
    creado_en timestamptz not null default now(),
    unique (don_id, orden)
);

create table if not exists public.dones_aprendidos (
    id uuid primary key default gen_random_uuid(),
    personaje_instancia_id uuid not null references public.personajes_instancias(id) on delete cascade,
    don_id uuid not null references public.dones_catalogo(id) on delete restrict,
    estado text not null default 'descubierto'
        check (estado in ('descubierto', 'aprendido', 'retirado')),
    descubierto_en timestamptz,
    aprendido_en timestamptz,
    retirado_en timestamptz,
    origen text not null default 'admin',
    motivo text,
    actualizado_en timestamptz not null default now(),
    unique (personaje_instancia_id, don_id)
);

create table if not exists public.dones_asignaciones (
    id uuid primary key default gen_random_uuid(),
    personaje_instancia_id uuid not null references public.personajes_instancias(id) on delete cascade,
    categoria_id uuid not null references public.dones_categorias(id) on delete cascade,
    espacio smallint not null check (espacio between 1 and 3),
    don_id uuid references public.dones_catalogo(id) on delete cascade,
    actualizado_en timestamptz not null default now(),
    unique (personaje_instancia_id, categoria_id, espacio),
    unique (personaje_instancia_id, categoria_id, don_id)
);

create table if not exists public.dones_auditoria (
    id bigint generated always as identity primary key,
    personaje_instancia_id uuid not null references public.personajes_instancias(id) on delete restrict,
    don_id uuid not null references public.dones_catalogo(id) on delete restrict,
    administrador_id uuid not null references auth.users(id) on delete restrict,
    accion text not null check (accion in ('conceder', 'retirar', 'descubrir')),
    motivo text,
    creado_en timestamptz not null default now()
);

create index if not exists idx_dones_categorias_tipo_orden
    on public.dones_categorias(tipo_id, orden) where activo;
create index if not exists idx_dones_catalogo_categoria_estado
    on public.dones_catalogo(categoria_id, estado);
create index if not exists idx_dones_aprendidos_personaje_estado
    on public.dones_aprendidos(personaje_instancia_id, estado);
create index if not exists idx_dones_asignaciones_personaje_categoria
    on public.dones_asignaciones(personaje_instancia_id, categoria_id);
create index if not exists idx_dones_auditoria_personaje_fecha
    on public.dones_auditoria(personaje_instancia_id, creado_en desc);

alter table public.personajes_instancias enable row level security;
alter table public.dones_tipos enable row level security;
alter table public.dones_categorias enable row level security;
alter table public.dones_catalogo enable row level security;
alter table public.dones_efectos_registro enable row level security;
alter table public.dones_composicion enable row level security;
alter table public.dones_aprendidos enable row level security;
alter table public.dones_asignaciones enable row level security;
alter table public.dones_auditoria enable row level security;

drop policy if exists personajes_instancias_select_owner on public.personajes_instancias;
create policy personajes_instancias_select_owner on public.personajes_instancias
for select to authenticated using ((select auth.uid()) = propietario_id);
drop policy if exists personajes_instancias_insert_owner on public.personajes_instancias;
create policy personajes_instancias_insert_owner on public.personajes_instancias
for insert to authenticated with check ((select auth.uid()) = propietario_id);
drop policy if exists personajes_instancias_update_owner on public.personajes_instancias;
create policy personajes_instancias_update_owner on public.personajes_instancias
for update to authenticated using ((select auth.uid()) = propietario_id)
with check ((select auth.uid()) = propietario_id);

drop policy if exists dones_tipos_read on public.dones_tipos;
create policy dones_tipos_read on public.dones_tipos
for select to authenticated using (activo);
drop policy if exists dones_tipos_admin on public.dones_tipos;
create policy dones_tipos_admin on public.dones_tipos
for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists dones_categorias_read on public.dones_categorias;
create policy dones_categorias_read on public.dones_categorias
for select to authenticated using (activo);
drop policy if exists dones_categorias_admin on public.dones_categorias;
create policy dones_categorias_admin on public.dones_categorias
for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists dones_catalogo_read_published on public.dones_catalogo;
create policy dones_catalogo_read_published on public.dones_catalogo
for select to authenticated using (estado = 'publicado' and visibilidad <> 'oculta');
drop policy if exists dones_catalogo_admin on public.dones_catalogo;
create policy dones_catalogo_admin on public.dones_catalogo
for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists dones_efectos_read on public.dones_efectos_registro;
create policy dones_efectos_read on public.dones_efectos_registro
for select to authenticated using (activo);
drop policy if exists dones_efectos_admin on public.dones_efectos_registro;
create policy dones_efectos_admin on public.dones_efectos_registro
for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists dones_composicion_read on public.dones_composicion;
create policy dones_composicion_read on public.dones_composicion
for select to authenticated using (
    exists (
        select 1 from public.dones_catalogo d
        where d.id = don_id and d.estado = 'publicado' and d.visibilidad <> 'oculta'
    )
);
drop policy if exists dones_composicion_admin on public.dones_composicion;
create policy dones_composicion_admin on public.dones_composicion
for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists dones_aprendidos_select_owner on public.dones_aprendidos;
create policy dones_aprendidos_select_owner on public.dones_aprendidos
for select to authenticated using (
    exists (
        select 1 from public.personajes_instancias p
        where p.id = personaje_instancia_id and p.propietario_id = (select auth.uid())
    )
);
drop policy if exists dones_aprendidos_admin_select on public.dones_aprendidos;
create policy dones_aprendidos_admin_select on public.dones_aprendidos
for select to authenticated using ((select public.is_admin()));

drop policy if exists dones_asignaciones_select_owner on public.dones_asignaciones;
create policy dones_asignaciones_select_owner on public.dones_asignaciones
for select to authenticated using (
    exists (
        select 1 from public.personajes_instancias p
        where p.id = personaje_instancia_id and p.propietario_id = (select auth.uid())
    )
);
drop policy if exists dones_asignaciones_admin_select on public.dones_asignaciones;
create policy dones_asignaciones_admin_select on public.dones_asignaciones
for select to authenticated using ((select public.is_admin()));

drop policy if exists dones_auditoria_admin_select on public.dones_auditoria;
create policy dones_auditoria_admin_select on public.dones_auditoria
for select to authenticated using ((select public.is_admin()));

grant select, insert, update on public.personajes_instancias to authenticated;
grant select on public.dones_tipos, public.dones_categorias, public.dones_catalogo,
    public.dones_efectos_registro, public.dones_composicion,
    public.dones_aprendidos, public.dones_asignaciones to authenticated;
grant select, insert, update, delete on public.dones_tipos, public.dones_categorias,
    public.dones_catalogo, public.dones_efectos_registro, public.dones_composicion to authenticated;
grant select on public.dones_auditoria to authenticated;
grant usage, select on sequence public.dones_auditoria_id_seq to authenticated;

create or replace function public.registrar_personaje_instancia_dones_v1(
    p_id uuid, p_nombre text, p_especie_id text default null
)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_owner uuid := auth.uid();
begin
    if v_owner is null then raise exception 'authentication_required'; end if;
    if p_id is null then raise exception 'character_instance_id_required'; end if;
    insert into public.personajes_instancias (id, propietario_id, nombre, especie_id)
    values (p_id, v_owner, left(coalesce(p_nombre, ''), 80), nullif(p_especie_id, ''))
    on conflict (id) do update
        set nombre = excluded.nombre, especie_id = excluded.especie_id, actualizado_en = now()
        where public.personajes_instancias.propietario_id = v_owner;
    if not exists (select 1 from public.personajes_instancias p where p.id = p_id and p.propietario_id = v_owner) then
        raise exception 'character_instance_not_owned';
    end if;
    return p_id;
end;
$$;

create or replace function public.admin_conceder_don_v1(
    p_personaje_instancia_id uuid, p_don_id uuid, p_motivo text default null
)
returns void language plpgsql security definer set search_path = ''
as $$
begin
    if auth.uid() is null or not public.is_admin() then raise exception 'admin_required'; end if;
    if not exists (select 1 from public.personajes_instancias p where p.id = p_personaje_instancia_id and p.propietario_id = auth.uid()) then
        raise exception 'character_instance_not_owned_by_admin';
    end if;
    if not exists (select 1 from public.dones_catalogo d where d.id = p_don_id and d.estado = 'publicado') then
        raise exception 'don_not_published';
    end if;
    insert into public.dones_aprendidos (
        personaje_instancia_id, don_id, estado, aprendido_en, retirado_en, origen, motivo, actualizado_en
    ) values (
        p_personaje_instancia_id, p_don_id, 'aprendido', now(), null, 'admin', nullif(left(p_motivo, 500), ''), now()
    )
    on conflict (personaje_instancia_id, don_id) do update
    set estado = 'aprendido', aprendido_en = now(), retirado_en = null,
        origen = 'admin', motivo = nullif(left(p_motivo, 500), ''), actualizado_en = now();
    insert into public.dones_auditoria (personaje_instancia_id, don_id, administrador_id, accion, motivo)
    values (p_personaje_instancia_id, p_don_id, auth.uid(), 'conceder', nullif(left(p_motivo, 500), ''));
end;
$$;

create or replace function public.admin_retirar_don_v1(
    p_personaje_instancia_id uuid, p_don_id uuid, p_motivo text default null
)
returns void language plpgsql security definer set search_path = ''
as $$
begin
    if auth.uid() is null or not public.is_admin() then raise exception 'admin_required'; end if;
    if not exists (select 1 from public.personajes_instancias p where p.id = p_personaje_instancia_id and p.propietario_id = auth.uid()) then
        raise exception 'character_instance_not_owned_by_admin';
    end if;
    update public.dones_aprendidos
    set estado = 'retirado', retirado_en = now(), actualizado_en = now(), motivo = nullif(left(p_motivo, 500), '')
    where personaje_instancia_id = p_personaje_instancia_id and don_id = p_don_id;
    delete from public.dones_asignaciones
    where personaje_instancia_id = p_personaje_instancia_id and don_id = p_don_id;
    insert into public.dones_auditoria (personaje_instancia_id, don_id, administrador_id, accion, motivo)
    values (p_personaje_instancia_id, p_don_id, auth.uid(), 'retirar', nullif(left(p_motivo, 500), ''));
end;
$$;

create or replace function public.asignar_don_v1(
    p_personaje_instancia_id uuid, p_categoria_id uuid, p_espacio smallint, p_don_id uuid default null
)
returns void language plpgsql security definer set search_path = ''
as $$
declare v_don_categoria uuid;
begin
    if auth.uid() is null then raise exception 'authentication_required'; end if;
    if p_espacio < 1 or p_espacio > 3 then raise exception 'invalid_slot'; end if;
    if not exists (select 1 from public.personajes_instancias p where p.id = p_personaje_instancia_id and p.propietario_id = auth.uid()) then
        raise exception 'character_instance_not_owned';
    end if;
    if not exists (select 1 from public.dones_categorias c where c.id = p_categoria_id and c.activo) then
        raise exception 'category_unavailable';
    end if;
    delete from public.dones_asignaciones
    where personaje_instancia_id = p_personaje_instancia_id and categoria_id = p_categoria_id and espacio = p_espacio;
    if p_don_id is null then return; end if;
    select d.categoria_id into v_don_categoria
    from public.dones_catalogo d
    join public.dones_aprendidos a on a.don_id = d.id
    where d.id = p_don_id and a.personaje_instancia_id = p_personaje_instancia_id
      and a.estado = 'aprendido' and d.estado = 'publicado';
    if v_don_categoria is null or v_don_categoria <> p_categoria_id then
        raise exception 'don_not_learned_or_wrong_category';
    end if;
    delete from public.dones_asignaciones
    where personaje_instancia_id = p_personaje_instancia_id and categoria_id = p_categoria_id and don_id = p_don_id;
    insert into public.dones_asignaciones (personaje_instancia_id, categoria_id, espacio, don_id, actualizado_en)
    values (p_personaje_instancia_id, p_categoria_id, p_espacio, p_don_id, now());
end;
$$;

revoke all on function public.registrar_personaje_instancia_dones_v1(uuid, text, text) from public, anon;
revoke all on function public.admin_conceder_don_v1(uuid, uuid, text) from public, anon;
revoke all on function public.admin_retirar_don_v1(uuid, uuid, text) from public, anon;
revoke all on function public.asignar_don_v1(uuid, uuid, smallint, uuid) from public, anon;
grant execute on function public.registrar_personaje_instancia_dones_v1(uuid, text, text) to authenticated;
grant execute on function public.admin_conceder_don_v1(uuid, uuid, text) to authenticated;
grant execute on function public.admin_retirar_don_v1(uuid, uuid, text) to authenticated;
grant execute on function public.asignar_don_v1(uuid, uuid, smallint, uuid) to authenticated;
