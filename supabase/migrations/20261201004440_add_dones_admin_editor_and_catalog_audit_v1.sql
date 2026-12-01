create table if not exists public.dones_catalogo_auditoria (
    id bigint generated always as identity primary key,
    don_id uuid not null references public.dones_catalogo(id) on delete restrict,
    administrador_id uuid not null references auth.users(id) on delete restrict,
    accion text not null check (accion in ('crear', 'editar', 'validar', 'publicar', 'deshabilitar', 'archivar', 'composicion')),
    version_definicion integer not null,
    cambios jsonb not null default '{}'::jsonb,
    creado_en timestamptz not null default now()
);

create index if not exists idx_dones_catalogo_auditoria_don_fecha
    on public.dones_catalogo_auditoria(don_id, creado_en desc);

alter table public.dones_catalogo_auditoria enable row level security;
drop policy if exists dones_catalogo_auditoria_admin_select on public.dones_catalogo_auditoria;
create policy dones_catalogo_auditoria_admin_select on public.dones_catalogo_auditoria
for select to authenticated using ((select public.is_admin()));
grant select on public.dones_catalogo_auditoria to authenticated;
grant usage, select on sequence public.dones_catalogo_auditoria_id_seq to authenticated;

create or replace function public.admin_guardar_don_v1(
    p_don_id uuid,
    p_payload jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_id uuid;
    v_actual public.dones_catalogo%rowtype;
    v_categoria uuid;
    v_estado text;
    v_accion text;
    v_nombre text;
    v_clave text;
    v_comportamiento text;
    v_tiene_efecto boolean;
begin
    if auth.uid() is null or not public.is_admin() then
        raise exception 'admin_required';
    end if;
    if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
        raise exception 'invalid_don_payload';
    end if;

    v_clave := nullif(btrim(p_payload->>'clave'), '');
    v_nombre := nullif(btrim(p_payload->>'nombre'), '');
    v_categoria := nullif(p_payload->>'categoria_id', '')::uuid;
    v_estado := coalesce(nullif(p_payload->>'estado', ''), 'borrador');
    v_comportamiento := nullif(btrim(p_payload->>'comportamiento_especial'), '');

    if v_clave is null or v_nombre is null or v_categoria is null then
        raise exception 'don_requires_key_name_and_category';
    end if;
    if v_estado not in ('borrador', 'validado', 'publicado', 'deshabilitado', 'archivado') then
        raise exception 'invalid_don_state';
    end if;
    if not exists (select 1 from public.dones_categorias c where c.id = v_categoria and c.activo) then
        raise exception 'don_category_unavailable';
    end if;

    if p_don_id is null then
        insert into public.dones_catalogo (
            clave, categoria_id, nombre, descripcion, icono, estado, visibilidad,
            visibilidad_requisitos, version_definicion, modalidad, activacion, coste,
            condiciones, objetivos, interrupciones, persistencia, requisitos_aprendizaje,
            comportamiento_especial, creado_por, actualizado_por
        ) values (
            v_clave, v_categoria, v_nombre, coalesce(p_payload->>'descripcion', ''),
            nullif(p_payload->>'icono', ''), v_estado,
            coalesce(nullif(p_payload->>'visibilidad', ''), 'publica'),
            coalesce(nullif(p_payload->>'visibilidad_requisitos', ''), 'publicos'),
            1,
            coalesce(nullif(p_payload->>'modalidad', ''), 'instantanea'),
            coalesce(p_payload->'activacion', '{}'::jsonb),
            coalesce(p_payload->'coste', '{}'::jsonb),
            coalesce(p_payload->'condiciones', '{}'::jsonb),
            coalesce(p_payload->'objetivos', '{}'::jsonb),
            coalesce(p_payload->'interrupciones', '{}'::jsonb),
            coalesce(p_payload->'persistencia', '{}'::jsonb),
            coalesce(p_payload->'requisitos_aprendizaje', '{}'::jsonb),
            v_comportamiento, auth.uid(), auth.uid()
        ) returning id into v_id;
        v_accion := 'crear';
    else
        select * into v_actual
        from public.dones_catalogo d
        where d.id = p_don_id
        for update;
        if not found then
            raise exception 'don_not_found';
        end if;
        update public.dones_catalogo
        set clave = v_clave,
            categoria_id = v_categoria,
            nombre = v_nombre,
            descripcion = coalesce(p_payload->>'descripcion', ''),
            icono = nullif(p_payload->>'icono', ''),
            estado = v_estado,
            visibilidad = coalesce(nullif(p_payload->>'visibilidad', ''), visibilidad),
            visibilidad_requisitos = coalesce(nullif(p_payload->>'visibilidad_requisitos', ''), visibilidad_requisitos),
            modalidad = coalesce(nullif(p_payload->>'modalidad', ''), modalidad),
            activacion = coalesce(p_payload->'activacion', activacion),
            coste = coalesce(p_payload->'coste', coste),
            condiciones = coalesce(p_payload->'condiciones', condiciones),
            objetivos = coalesce(p_payload->'objetivos', objetivos),
            interrupciones = coalesce(p_payload->'interrupciones', interrupciones),
            persistencia = coalesce(p_payload->'persistencia', persistencia),
            requisitos_aprendizaje = coalesce(p_payload->'requisitos_aprendizaje', requisitos_aprendizaje),
            comportamiento_especial = v_comportamiento,
            version_definicion = version_definicion + 1,
            actualizado_por = auth.uid(),
            actualizado_en = now()
        where id = p_don_id
        returning id into v_id;
        v_accion := 'editar';
    end if;

    if v_estado = 'publicado' then
        select exists (
            select 1 from public.dones_composicion c
            join public.dones_efectos_registro e on e.clave = c.efecto_clave and e.activo
            where c.don_id = v_id
        ) into v_tiene_efecto;
        if not v_tiene_efecto and v_comportamiento is null then
            raise exception 'published_don_requires_effect_or_special_behavior';
        end if;
        if v_accion = 'editar' and v_actual.estado <> 'publicado' then
            v_accion := 'publicar';
        end if;
    elsif v_estado = 'validado' and v_accion = 'editar' then
        v_accion := 'validar';
    elsif v_estado = 'deshabilitado' and v_accion = 'editar' then
        v_accion := 'deshabilitar';
    elsif v_estado = 'archivado' and v_accion = 'editar' then
        v_accion := 'archivar';
    end if;

    insert into public.dones_catalogo_auditoria (
        don_id, administrador_id, accion, version_definicion, cambios
    )
    select v_id, auth.uid(), v_accion, d.version_definicion, p_payload
    from public.dones_catalogo d where d.id = v_id;

    return v_id;
end;
$$;

create or replace function public.admin_guardar_composicion_don_v1(
    p_don_id uuid,
    p_efectos jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_item jsonb;
    v_clave text;
    v_orden integer := 0;
    v_version integer;
begin
    if auth.uid() is null or not public.is_admin() then
        raise exception 'admin_required';
    end if;
    if p_efectos is null or jsonb_typeof(p_efectos) <> 'array' or jsonb_array_length(p_efectos) > 12 then
        raise exception 'invalid_effect_composition';
    end if;
    select d.version_definicion into v_version
    from public.dones_catalogo d where d.id = p_don_id for update;
    if not found then
        raise exception 'don_not_found';
    end if;

    for v_item in select value from jsonb_array_elements(p_efectos)
    loop
        if jsonb_typeof(v_item) <> 'object' then
            raise exception 'invalid_effect_entry';
        end if;
        v_clave := nullif(btrim(v_item->>'efecto_clave'), '');
        if v_clave is null or not exists (
            select 1 from public.dones_efectos_registro e
            where e.clave = v_clave and e.activo
        ) then
            raise exception 'effect_not_allowed';
        end if;
        if jsonb_typeof(coalesce(v_item->'parametros', '{}'::jsonb)) <> 'object'
            or jsonb_typeof(coalesce(v_item->'objetivo', '{}'::jsonb)) <> 'object'
            or jsonb_typeof(coalesce(v_item->'duracion', '{}'::jsonb)) <> 'object' then
            raise exception 'invalid_effect_parameters';
        end if;
        insert into public.dones_composicion (
            don_id, efecto_clave, orden, parametros, objetivo, duracion
        ) values (
            p_don_id, v_clave, v_orden,
            coalesce(v_item->'parametros', '{}'::jsonb),
            coalesce(v_item->'objetivo', '{}'::jsonb),
            coalesce(v_item->'duracion', '{}'::jsonb)
        );
        v_orden := v_orden + 1;
    end loop;

    delete from public.dones_composicion
    where don_id = p_don_id and orden >= v_orden;

    update public.dones_catalogo
    set version_definicion = version_definicion + 1,
        actualizado_por = auth.uid(),
        actualizado_en = now()
    where id = p_don_id;

    insert into public.dones_catalogo_auditoria (
        don_id, administrador_id, accion, version_definicion, cambios
    )
    select p_don_id, auth.uid(), 'composicion', d.version_definicion, p_efectos
    from public.dones_catalogo d where d.id = p_don_id;
end;
$$;

revoke all on function public.admin_guardar_don_v1(uuid, jsonb) from public, anon;
revoke all on function public.admin_guardar_composicion_don_v1(uuid, jsonb) from public, anon;
grant execute on function public.admin_guardar_don_v1(uuid, jsonb) to authenticated;
grant execute on function public.admin_guardar_composicion_don_v1(uuid, jsonb) to authenticated;
