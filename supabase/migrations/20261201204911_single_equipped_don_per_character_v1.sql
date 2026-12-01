-- One equipped Don per character, across all affinities.
-- Keep the most recently equipped Don that is still learned and published.
with elegibles as (
  select
    a.id,
    row_number() over (
      partition by a.personaje_instancia_id
      order by a.actualizado_en desc, a.id
    ) as orden
  from public.dones_asignaciones a
  join public.dones_aprendidos ap
    on ap.personaje_instancia_id = a.personaje_instancia_id
   and ap.don_id = a.don_id
   and ap.estado = 'aprendido'
  join public.dones_catalogo d
    on d.id = a.don_id
   and d.estado = 'publicado'
  join public.dones_categorias c
    on c.id = d.categoria_id
   and c.activo
  join public.dones_tipos t
    on t.id = c.tipo_id
   and t.activo
  where a.don_id is not null
)
delete from public.dones_asignaciones a
where not exists (
  select 1
  from elegibles e
  where e.id = a.id
    and e.orden = 1
);

create unique index if not exists dones_asignaciones_un_don_por_personaje_uidx
  on public.dones_asignaciones (personaje_instancia_id);

create or replace function public.equipar_don_v1(
  p_personaje_instancia_id uuid,
  p_don_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_tipo_id text;
  v_categoria_id uuid;
begin
  if auth.uid() is null then
    raise exception 'authentication_required';
  end if;

  if not exists (
    select 1
    from public.personajes_instancias p
    where p.id = p_personaje_instancia_id
      and p.propietario_id = auth.uid()
  ) then
    raise exception 'character_instance_not_owned';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_personaje_instancia_id::text, 0)
  );

  delete from public.dones_asignaciones
  where personaje_instancia_id = p_personaje_instancia_id;

  if p_don_id is null then
    return;
  end if;

  select c.tipo_id, c.id
    into v_tipo_id, v_categoria_id
  from public.dones_catalogo d
  join public.dones_categorias c
    on c.id = d.categoria_id
  join public.dones_tipos t
    on t.id = c.tipo_id
  join public.dones_aprendidos ap
    on ap.don_id = d.id
   and ap.personaje_instancia_id = p_personaje_instancia_id
  where d.id = p_don_id
    and d.estado = 'publicado'
    and c.activo
    and t.activo
    and ap.estado = 'aprendido';

  if v_tipo_id is null or v_categoria_id is null then
    raise exception 'don_not_learned_or_unavailable';
  end if;

  insert into public.dones_asignaciones (
    personaje_instancia_id,
    tipo_id,
    categoria_id,
    espacio,
    don_id,
    actualizado_en
  )
  values (
    p_personaje_instancia_id,
    v_tipo_id,
    v_categoria_id,
    1,
    p_don_id,
    now()
  );
end;
$function$;

-- Keep old clients from bypassing the single-equipped-Don invariant.
create or replace function public.asignar_don_v1(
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
begin
  perform public.equipar_don_v1(p_personaje_instancia_id, p_don_id);
end;
$function$;

revoke all on function public.equipar_don_v1(uuid, uuid) from public, anon;
grant execute on function public.equipar_don_v1(uuid, uuid) to authenticated;
revoke all on function public.asignar_don_v1(uuid, text, smallint, uuid) from public, anon;
grant execute on function public.asignar_don_v1(uuid, text, smallint, uuid) to authenticated;

comment on function public.equipar_don_v1(uuid, uuid)
  is 'Equip or unequip the only Don assigned to a character, across all affinities.';
