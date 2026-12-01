-- Public player access to published Dones, while catalog authoring stays admin-only.
create or replace function public.aprender_don_propio_v1(
    p_personaje_instancia_id uuid,
    p_don_id uuid
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
    if auth.uid() is null then
        raise exception 'authentication_required';
    end if;

    if p_personaje_instancia_id is null or not exists (
        select 1
        from public.personajes_instancias p
        where p.id = p_personaje_instancia_id
          and p.propietario_id = auth.uid()
    ) then
        raise exception 'character_instance_not_owned';
    end if;

    if p_don_id is null or not exists (
        select 1
        from public.dones_catalogo d
        join public.dones_categorias c on c.id = d.categoria_id
        where d.id = p_don_id
          and d.estado = 'publicado'
          and d.visibilidad in ('publica', 'descubrible')
          and c.activo = true
    ) then
        raise exception 'don_not_available_for_learning';
    end if;

    insert into public.dones_aprendidos (
        personaje_instancia_id, don_id, estado, descubierto_en,
        aprendido_en, retirado_en, origen, motivo, actualizado_en
    ) values (
        p_personaje_instancia_id, p_don_id, 'aprendido', now(),
        now(), null, 'jugador', null, now()
    )
    on conflict (personaje_instancia_id, don_id) do update
    set estado = 'aprendido',
        aprendido_en = coalesce(public.dones_aprendidos.aprendido_en, now()),
        retirado_en = null,
        origen = 'jugador',
        motivo = null,
        actualizado_en = now()
    where public.dones_aprendidos.estado <> 'aprendido';
end;
$function$;

revoke all on function public.aprender_don_propio_v1(uuid, uuid) from public, anon;
grant execute on function public.aprender_don_propio_v1(uuid, uuid) to authenticated;

-- The view must apply the caller's RLS policies instead of bypassing them.
alter view public.dones_catalogo_visible set (security_invoker = true);

-- Dones are an account-only game feature: no anonymous API access.
revoke all privileges on table
    public.dones_tipos,
    public.dones_categorias,
    public.dones_catalogo,
    public.dones_composicion,
    public.dones_efectos_registro,
    public.dones_comportamientos_especiales,
    public.dones_aprendidos,
    public.dones_asignaciones,
    public.dones_auditoria,
    public.dones_catalogo_auditoria,
    public.personajes_instancias
from anon;

revoke all privileges on table public.dones_catalogo_visible from anon;

-- All client mutations go through validated RPCs. RLS still scopes reads to the
-- current player's character, and admin RPCs remain protected by is_admin().
revoke insert, update, delete, truncate, references, trigger on table
    public.dones_tipos,
    public.dones_categorias,
    public.dones_catalogo,
    public.dones_composicion,
    public.dones_efectos_registro,
    public.dones_comportamientos_especiales,
    public.dones_aprendidos,
    public.dones_asignaciones,
    public.dones_auditoria,
    public.dones_catalogo_auditoria
from authenticated;

grant select on table
    public.dones_tipos,
    public.dones_categorias,
    public.dones_catalogo,
    public.dones_composicion,
    public.dones_efectos_registro,
    public.dones_comportamientos_especiales,
    public.dones_aprendidos,
    public.dones_asignaciones,
    public.dones_auditoria,
    public.dones_catalogo_auditoria,
    public.personajes_instancias,
    public.dones_catalogo_visible
to authenticated;
