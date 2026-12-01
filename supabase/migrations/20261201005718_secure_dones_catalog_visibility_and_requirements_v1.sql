create or replace function public.don_visible_para_usuario_v1(p_don_id uuid)
returns boolean language plpgsql stable security definer set search_path = ''
as $$
declare
    v_estado text;
    v_visibilidad text;
begin
    if auth.uid() is null then return false; end if;
    if public.is_admin() then
        return exists (select 1 from public.dones_catalogo d where d.id = p_don_id);
    end if;
    select d.estado, d.visibilidad into v_estado, v_visibilidad
    from public.dones_catalogo d where d.id = p_don_id;
    if not found or v_estado <> 'publicado' then return false; end if;
    if v_visibilidad <> 'oculta' then return true; end if;
    return exists (
        select 1 from public.dones_aprendidos a
        join public.personajes_instancias p on p.id = a.personaje_instancia_id
        where a.don_id = p_don_id and a.estado = 'aprendido'
          and p.propietario_id = auth.uid()
    );
end;
$$;

create or replace view public.dones_catalogo_visible as
select
    d.id, d.clave, d.categoria_id, d.nombre, d.descripcion, d.icono, d.estado,
    d.visibilidad, d.visibilidad_requisitos, d.version_definicion, d.modalidad,
    d.activacion, d.coste, d.condiciones, d.objetivos, d.interrupciones,
    d.persistencia,
    case
        when public.is_admin() or d.visibilidad_requisitos = 'publicos'
            then d.requisitos_aprendizaje
        when d.visibilidad_requisitos = 'parciales'
            then jsonb_strip_nulls(jsonb_build_object(
                'publicos', d.requisitos_aprendizaje->'publicos',
                'parciales', d.requisitos_aprendizaje->'parciales'
            ))
        else '{}'::jsonb
    end as requisitos_aprendizaje,
    d.comportamiento_especial
from public.dones_catalogo d
where public.is_admin()
   or (
       d.estado = 'publicado'
       and (
           d.visibilidad <> 'oculta'
           or exists (
               select 1 from public.dones_aprendidos a
               join public.personajes_instancias p on p.id = a.personaje_instancia_id
               where a.don_id = d.id and a.estado = 'aprendido'
                 and p.propietario_id = auth.uid()
           )
       )
   );

grant select on public.dones_catalogo_visible to authenticated;
revoke select on public.dones_catalogo from authenticated;

drop policy if exists dones_composicion_read on public.dones_composicion;
create policy dones_composicion_read on public.dones_composicion
for select to authenticated using (public.don_visible_para_usuario_v1(don_id));

revoke all on function public.don_visible_para_usuario_v1(uuid) from public, anon;
grant execute on function public.don_visible_para_usuario_v1(uuid) to authenticated;
