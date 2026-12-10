-- Profesiones de Artesano y Cuidador, con sus responsables institucionales.
-- El cultivo permanece integrado en Herbolario de Torres (Abel).

alter table public.instituciones
  add column if not exists responsable_personaje_game_id uuid
  references public.personajes_game(id) on delete set null;

insert into public.instituciones (id, nombre, reino, tipo, descripcion, funcion, responsable_personaje_game_id)
select gen_random_uuid(), 'Taller de Oficios', 'Torres', 'Oficios',
       'Institución dedicada a la fabricación, reparación y mantenimiento de herramientas y objetos de Torres.',
       'Organiza trabajos de fabricación, reparación y pedidos de otras instituciones.',
       'c84d2653-4244-40f5-a094-d19d14c308a0'::uuid
where not exists (select 1 from public.instituciones where reino='Torres' and nombre='Taller de Oficios');

insert into public.instituciones (id, nombre, reino, tipo, descripcion, funcion, responsable_personaje_game_id)
select gen_random_uuid(), 'Casa de Cuidado', 'Torres', 'Cuidado',
       'Institución dedicada a la atención de animales y al mantenimiento de sus espacios de cuidado.',
       'Organiza tareas de alimentación, observación, atención y mantenimiento de los espacios para animales.',
       '010f41fd-6c8f-4a1c-bf62-83a8c7939c25'::uuid
where not exists (select 1 from public.instituciones where reino='Torres' and nombre='Casa de Cuidado');

insert into public.institucion_cargos (id, institucion_id, nombre, descripcion, orden, activo, beneficios)
select gen_random_uuid(), i.id, 'Artesano',
       'Fabricación, reparación y mantenimiento de herramientas y objetos.', 1, true, '[]'::jsonb
from public.instituciones i
where i.reino='Torres' and i.nombre='Taller de Oficios'
and not exists (select 1 from public.institucion_cargos c where c.institucion_id=i.id and c.nombre='Artesano');

insert into public.institucion_cargos (id, institucion_id, nombre, descripcion, orden, activo, beneficios)
select gen_random_uuid(), i.id, 'Cuidador',
       'Atención de animales, observación de su bienestar y mantenimiento de sus espacios.', 1, true, '[]'::jsonb
from public.instituciones i
where i.reino='Torres' and i.nombre='Casa de Cuidado'
and not exists (select 1 from public.institucion_cargos c where c.institucion_id=i.id and c.nombre='Cuidador');

update public.institucion_cargos
set nombre='Investigadora',
    descripcion='Investigación y estudio de fenómenos de Oris dentro de la Casa de Estudio.'
where institucion_id='0d3654c2-ba67-49a6-b3d4-828901c9ac27'
  and nombre='Investigador';

update public.instituciones
set responsable_personaje_game_id='c84d2653-4244-40f5-a094-d19d14c308a0'
where reino='Torres' and nombre='Taller de Oficios';

update public.instituciones
set responsable_personaje_game_id='010f41fd-6c8f-4a1c-bf62-83a8c7939c25'
where reino='Torres' and nombre='Casa de Cuidado';
