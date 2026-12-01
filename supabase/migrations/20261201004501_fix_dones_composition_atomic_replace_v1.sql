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
begin
    if auth.uid() is null or not public.is_admin() then
        raise exception 'admin_required';
    end if;
    if p_efectos is null or jsonb_typeof(p_efectos) <> 'array' or jsonb_array_length(p_efectos) > 12 then
        raise exception 'invalid_effect_composition';
    end if;
    perform 1 from public.dones_catalogo d where d.id = p_don_id for update;
    if not found then
        raise exception 'don_not_found';
    end if;

    -- El reemplazo ocurre dentro de una sola transacción; cualquier error revierte
    -- también este borrado y conserva la composición anterior.
    delete from public.dones_composicion where don_id = p_don_id;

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
