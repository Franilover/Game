-- Reemplaza las categorías elementales químicas por las afinidades elementales
-- canónicas que ya existen en garumi_elementos. Las categorías antiguas se
-- conservan inactivas para no romper referencias históricas de personajes.
alter table public.dones_categorias
  drop constraint if exists dones_categorias_referencia_tipo_check;

alter table public.dones_categorias
  add constraint dones_categorias_referencia_tipo_check
  check (referencia_tipo = any (array['elemento'::text, 'garumi_elemento'::text, 'oris'::text, 'propia'::text]));

-- Las tres categorías iniciales conservan sus Dones, pero pasan a apuntar
-- a la afinidad canónica correspondiente.
update public.dones_categorias c
set clave = 'garumi_elemento:' || e.id::text,
    nombre = e.nombre,
    referencia_tipo = 'garumi_elemento',
    referencia_id = e.id::text,
    orden = e.orden,
    activo = true,
    actualizado_en = now()
from public.garumi_elementos e
where c.tipo_id = 'elementales'
  and (
    (c.clave = 'propia:fuego' and e.codigo = 'terabs') or
    (c.clave = 'propia:agua' and e.codigo = 'nayrel') or
    (c.clave = 'propia:aire' and e.codigo = 'auvra')
  );

-- Desactiva las 67 categorías procedentes del catálogo de materiales/química.
update public.dones_categorias
set activo = false,
    actualizado_en = now()
where tipo_id = 'elementales'
  and referencia_tipo = 'elemento';

-- Crea las afinidades restantes desde Supabase, sin listas locales en Godot.
insert into public.dones_categorias
  (tipo_id, clave, nombre, referencia_tipo, referencia_id, orden, activo)
select
  'elementales',
  'garumi_elemento:' || e.id::text,
  e.nombre,
  'garumi_elemento',
  e.id::text,
  e.orden,
  true
from public.garumi_elementos e
where e.vigente = true
on conflict (tipo_id, clave) do update
set nombre = excluded.nombre,
    referencia_tipo = excluded.referencia_tipo,
    referencia_id = excluded.referencia_id,
    orden = excluded.orden,
    activo = true,
    actualizado_en = now();

-- Mantiene inactivas las afinidades marcadas como no vigentes.
update public.dones_categorias c
set activo = false,
    actualizado_en = now()
from public.garumi_elementos e
where c.tipo_id = 'elementales'
  and c.referencia_tipo = 'garumi_elemento'
  and c.referencia_id = e.id::text
  and e.vigente = false;
