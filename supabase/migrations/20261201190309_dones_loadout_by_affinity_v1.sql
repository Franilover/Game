-- Los tres espacios pertenecen a la afinidad principal, no a una categoría/grupo.
alter table public.dones_asignaciones
  add column if not exists tipo_id text;

update public.dones_asignaciones a
set tipo_id = c.tipo_id
from public.dones_categorias c
where a.categoria_id = c.id
  and a.tipo_id is null;

-- Si varias categorías antiguas ocupaban el mismo espacio de una afinidad,
-- conserva la asignación modificada más recientemente.
with duplicadas as (
  select id,
         row_number() over (
           partition by personaje_instancia_id, tipo_id, espacio
           order by actualizado_en desc, id
         ) as posicion
  from public.dones_asignaciones
)
delete from public.dones_asignaciones a
using duplicadas d
where a.id = d.id and d.posicion > 1;

alter table public.dones_asignaciones
  alter column tipo_id set not null,
  alter column categoria_id drop not null;

-- La categoría/grupo deja de formar parte de la asignación; solo queda la afinidad.
update public.dones_asignaciones set categoria_id = null where categoria_id is not null;

alter table public.dones_asignaciones
  drop constraint if exists dones_asignaciones_personaje_instancia_id_categoria_id_don__key,
  drop constraint if exists dones_asignaciones_personaje_instancia_id_categoria_id_espa_key;

alter table public.dones_asignaciones
  add constraint dones_asignaciones_tipo_id_fkey
  foreign key (tipo_id) references public.dones_tipos(id) on delete cascade;

create unique index if not exists dones_asignaciones_personaje_tipo_espacio_uidx
  on public.dones_asignaciones(personaje_instancia_id, tipo_id, espacio);

create unique index if not exists dones_asignaciones_personaje_tipo_don_uidx
  on public.dones_asignaciones(personaje_instancia_id, tipo_id, don_id)
  where don_id is not null;

drop function if exists public.asignar_don_v1(uuid, uuid, smallint, uuid);

create function public.asignar_don_v1(
  p_personaje_instancia_id uuid,
  p_tipo_id text,
  p_espacio smallint,
  p_don_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_don_tipo text;
begin
  if auth.uid() is null then
    raise exception 'authentication_required';
  end if;
  if p_espacio < 1 or p_espacio > 3 then
    raise exception 'invalid_slot';
  end if;
  if not exists (
    select 1 from public.personajes_instancias p
    where p.id = p_personaje_instancia_id and p.propietario_id = auth.uid()
  ) then
    raise exception 'character_instance_not_owned';
  end if;
  if not exists (
    select 1 from public.dones_tipos t
    where t.id = p_tipo_id and t.activo
  ) then
    raise exception 'affinity_unavailable';
  end if;

  delete from public.dones_asignaciones
  where personaje_instancia_id = p_personaje_instancia_id
    and tipo_id = p_tipo_id
    and espacio = p_espacio;

  if p_don_id is null then
    return;
  end if;

  select c.tipo_id into v_don_tipo
  from public.dones_catalogo d
  join public.dones_categorias c on c.id = d.categoria_id
  join public.dones_aprendidos a on a.don_id = d.id
  where d.id = p_don_id
    and a.personaje_instancia_id = p_personaje_instancia_id
    and a.estado = 'aprendido'
    and d.estado = 'publicado'
    and c.activo;

  if v_don_tipo is null or v_don_tipo <> p_tipo_id then
    raise exception 'don_not_learned_or_wrong_affinity';
  end if;

  delete from public.dones_asignaciones
  where personaje_instancia_id = p_personaje_instancia_id
    and tipo_id = p_tipo_id
    and don_id = p_don_id;

  insert into public.dones_asignaciones (
    personaje_instancia_id, tipo_id, categoria_id, espacio, don_id, actualizado_en
  ) values (
    p_personaje_instancia_id, p_tipo_id, null, p_espacio, p_don_id, now()
  );
end;
$function$;

revoke all on function public.asignar_don_v1(uuid, text, smallint, uuid) from public, anon;
grant execute on function public.asignar_don_v1(uuid, text, smallint, uuid) to authenticated;
