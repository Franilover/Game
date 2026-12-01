create table if not exists public.dones_comportamientos_especiales (
    id text primary key,
    nombre text not null,
    descripcion text not null default '',
    version_contrato integer not null default 1 check (version_contrato > 0),
    activo boolean not null default true,
    creado_en timestamptz not null default now(),
    actualizado_en timestamptz not null default now()
);
alter table public.dones_comportamientos_especiales enable row level security;
drop policy if exists dones_comportamientos_especiales_read on public.dones_comportamientos_especiales;
create policy dones_comportamientos_especiales_read on public.dones_comportamientos_especiales
for select to authenticated using (activo);
drop policy if exists dones_comportamientos_especiales_admin_read on public.dones_comportamientos_especiales;
create policy dones_comportamientos_especiales_admin_read on public.dones_comportamientos_especiales
for select to authenticated using ((select public.is_admin()));
grant select on public.dones_comportamientos_especiales to authenticated;
revoke insert, update, delete on public.dones_tipos, public.dones_catalogo,
    public.dones_efectos_registro, public.dones_composicion,
    public.dones_comportamientos_especiales from authenticated;

create or replace function public.admin_guardar_don_v1(p_don_id uuid, p_payload jsonb)
returns uuid language plpgsql security definer set search_path = ''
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
    v_field text;
    v_json jsonb;
begin
    if auth.uid() is null or not public.is_admin() then raise exception 'admin_required'; end if;
    if p_payload is null or jsonb_typeof(p_payload) <> 'object' then raise exception 'invalid_don_payload'; end if;
    v_clave := nullif(btrim(p_payload->>'clave'), '');
    v_nombre := nullif(btrim(p_payload->>'nombre'), '');
    v_categoria := nullif(p_payload->>'categoria_id', '')::uuid;
    v_estado := coalesce(nullif(p_payload->>'estado', ''), 'borrador');
    v_comportamiento := nullif(btrim(p_payload->>'comportamiento_especial'), '');
    if v_clave is null or v_nombre is null or v_categoria is null then raise exception 'don_requires_key_name_and_category'; end if;
    if v_estado not in ('borrador', 'validado', 'publicado', 'deshabilitado', 'archivado') then raise exception 'invalid_don_state'; end if;
    if not exists (select 1 from public.dones_categorias c where c.id = v_categoria and c.activo) then raise exception 'don_category_unavailable'; end if;
    if v_comportamiento is not null and not exists (
        select 1 from public.dones_comportamientos_especiales b where b.id = v_comportamiento and b.activo
    ) then raise exception 'special_behavior_not_allowed'; end if;
    foreach v_field in array array[
        'activacion', 'coste', 'condiciones', 'objetivos',
        'interrupciones', 'persistencia', 'requisitos_aprendizaje'
    ] loop
        v_json := coalesce(p_payload->v_field, '{}'::jsonb);
        if jsonb_typeof(v_json) <> 'object' then raise exception 'invalid_json_object_field:%', v_field; end if;
    end loop;
    v_json := coalesce(p_payload->'coste', '{}'::jsonb);
    if coalesce((v_json->>'total')::numeric, 0) < 0
        or coalesce((v_json->>'inicial')::numeric, 0) < 0
        or coalesce((v_json->>'por_pulso')::numeric, 0) < 0
        or coalesce((v_json->>'eterium')::numeric, 0) < 0 then
        raise exception 'negative_don_cost';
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
            coalesce(nullif(p_payload->>'visibilidad_requisitos', ''), 'publicos'), 1,
            coalesce(nullif(p_payload->>'modalidad', ''), 'instantanea'),
            coalesce(p_payload->'activacion', '{}'::jsonb), coalesce(p_payload->'coste', '{}'::jsonb),
            coalesce(p_payload->'condiciones', '{}'::jsonb), coalesce(p_payload->'objetivos', '{}'::jsonb),
            coalesce(p_payload->'interrupciones', '{}'::jsonb), coalesce(p_payload->'persistencia', '{}'::jsonb),
            coalesce(p_payload->'requisitos_aprendizaje', '{}'::jsonb),
            v_comportamiento, auth.uid(), auth.uid()
        ) returning id into v_id;
        v_accion := 'crear';
    else
        select * into v_actual from public.dones_catalogo d where d.id = p_don_id for update;
        if not found then raise exception 'don_not_found'; end if;
        update public.dones_catalogo
        set clave = v_clave, categoria_id = v_categoria, nombre = v_nombre,
            descripcion = coalesce(p_payload->>'descripcion', ''), icono = nullif(p_payload->>'icono', ''),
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
            actualizado_por = auth.uid(), actualizado_en = now()
        where id = p_don_id returning id into v_id;
        v_accion := 'editar';
    end if;

    if v_estado = 'publicado' then
        select exists (
            select 1 from public.dones_composicion c
            join public.dones_efectos_registro e on e.clave = c.efecto_clave and e.activo
            where c.don_id = v_id
        ) into v_tiene_efecto;
        if not v_tiene_efecto and not exists (
            select 1 from public.dones_comportamientos_especiales b
            where b.id = v_comportamiento and b.activo
        ) then raise exception 'published_don_requires_effect_or_allowed_special_behavior'; end if;
        if v_accion = 'editar' and v_actual.estado <> 'publicado' then v_accion := 'publicar'; end if;
    elsif v_estado = 'validado' and v_accion = 'editar' then v_accion := 'validar';
    elsif v_estado = 'deshabilitado' and v_accion = 'editar' then v_accion := 'deshabilitar';
    elsif v_estado = 'archivado' and v_accion = 'editar' then v_accion := 'archivar';
    end if;

    insert into public.dones_catalogo_auditoria (don_id, administrador_id, accion, version_definicion, cambios)
    select v_id, auth.uid(), v_accion, d.version_definicion, p_payload
    from public.dones_catalogo d where d.id = v_id;
    return v_id;
end;
$$;

revoke all on function public.admin_guardar_don_v1(uuid, jsonb) from public, anon;
grant execute on function public.admin_guardar_don_v1(uuid, jsonb) to authenticated;
