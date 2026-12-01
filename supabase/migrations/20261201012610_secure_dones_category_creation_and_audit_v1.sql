-- Category creation is part of the canonical Dones catalog and must be audited.
alter table public.dones_catalogo_auditoria
    alter column don_id drop not null,
    add column categoria_id uuid references public.dones_categorias(id) on delete restrict;

alter table public.dones_catalogo_auditoria
    drop constraint dones_catalogo_auditoria_accion_check,
    add constraint dones_catalogo_auditoria_accion_check
        check (accion = any (array[
            'crear'::text,
            'editar'::text,
            'validar'::text,
            'publicar'::text,
            'deshabilitar'::text,
            'archivar'::text,
            'composicion'::text,
            'crear_categoria'::text
        ])),
    add constraint dones_catalogo_auditoria_objetivo_check
        check (
            (don_id is not null and categoria_id is null)
            or (don_id is null and categoria_id is not null)
        );

create index if not exists idx_dones_catalogo_auditoria_categoria_fecha
    on public.dones_catalogo_auditoria(categoria_id, creado_en desc);

-- The client may read categories, but all catalog writes go through audited RPCs.
revoke insert, update, delete on public.dones_categorias from authenticated;

create or replace function public.admin_crear_categoria_don_v1(
    p_tipo_id text,
    p_clave text,
    p_nombre text,
    p_orden integer default 0
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
    v_clave text;
    v_nombre text;
    v_id uuid;
    v_orden integer;
begin
    if auth.uid() is null or not public.is_admin() then
        raise exception 'admin_required';
    end if;

    v_clave := lower(btrim(coalesce(p_clave, '')));
    v_nombre := btrim(coalesce(p_nombre, ''));
    v_orden := greatest(least(coalesce(p_orden, 0), 999), 0);

    if v_clave !~ '^[a-z0-9][a-z0-9_-]{1,59}$' then
        raise exception 'invalid_category_key';
    end if;
    if v_nombre = '' or char_length(v_nombre) > 80 then
        raise exception 'invalid_category_name';
    end if;
    if not exists (
        select 1
        from public.dones_tipos t
        where t.id = p_tipo_id and t.activo
    ) then
        raise exception 'don_type_unavailable';
    end if;

    v_clave := 'propia:' || v_clave;
    if exists (
        select 1
        from public.dones_categorias c
        where c.tipo_id = p_tipo_id and c.clave = v_clave
    ) then
        raise exception 'don_category_already_exists';
    end if;

    insert into public.dones_categorias (
        tipo_id, clave, nombre, referencia_tipo, orden, activo
    ) values (
        p_tipo_id, v_clave, v_nombre, 'propia', v_orden, true
    )
    returning id into v_id;

    insert into public.dones_catalogo_auditoria (
        don_id, categoria_id, administrador_id, accion, version_definicion, cambios
    ) values (
        null,
        v_id,
        auth.uid(),
        'crear_categoria',
        1,
        jsonb_build_object(
            'tipo_id', p_tipo_id,
            'clave', v_clave,
            'nombre', v_nombre,
            'orden', v_orden
        )
    );

    return v_id;
end;
$$;

revoke all on function public.admin_crear_categoria_don_v1(text, text, text, integer) from public, anon;
grant execute on function public.admin_crear_categoria_don_v1(text, text, text, integer) to authenticated;
