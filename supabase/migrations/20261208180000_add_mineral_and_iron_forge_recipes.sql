-- Materiales metalurgicos y componentes para la forja.
-- Los minerales son recursos sin procesar; Carbon existente es el combustible procesado.
insert into public.items
(id,nombre,descripcion,origen,publicado,categoria,propiedades_fisicas)
values
('c1000000-0000-4000-8000-000000000001','Mineral de Hierro','Mineral extraído que contiene hierro y debe fundirse para obtener metal utilizable.','Natural',false,'Recurso','{"estado":"solido","familia":"mineral"}'::jsonb),
('c1000000-0000-4000-8000-000000000002','Mineral de Cobre','Mineral extraído del que se obtiene cobre mediante fundición.','Natural',false,'Recurso','{"estado":"solido","familia":"mineral"}'::jsonb),
('c1000000-0000-4000-8000-000000000003','Mineral de Carbón','Carbón sin procesar, extraído directamente del yacimiento.','Natural',false,'Recurso','{"estado":"solido","familia":"mineral","combustible":false}'::jsonb),
('c1000000-0000-4000-8000-000000000004','Lingote de Hierro','Hierro fundido y moldeado, listo para trabajarse en la forja.','Artificial',false,'Recurso','{"estado":"solido","familia":"metal","metal":"hierro"}'::jsonb),
('c1000000-0000-4000-8000-000000000005','Lingote de Cobre','Cobre fundido y moldeado, listo para trabajarse.','Artificial',false,'Recurso','{"estado":"solido","familia":"metal","metal":"cobre"}'::jsonb),
('c1000000-0000-4000-8000-000000000006','Punta de Hacha de Hierro','Hoja de hierro forjada para montar en un mango.','Artificial',false,'Componente','{"estado":"solido","familia":"componente_herramienta"}'::jsonb),
('c1000000-0000-4000-8000-000000000007','Punta de Azada de Hierro','Hoja de hierro forjada para trabajar la tierra.','Artificial',false,'Componente','{"estado":"solido","familia":"componente_herramienta"}'::jsonb),
('c1000000-0000-4000-8000-000000000008','Punta de Pala de Hierro','Hoja de hierro forjada para montar en una pala.','Artificial',false,'Componente','{"estado":"solido","familia":"componente_herramienta"}'::jsonb),
('c1000000-0000-4000-8000-000000000009','Punta de Pico de Hierro','Cabeza de hierro forjada para montar en un pico.','Artificial',false,'Componente','{"estado":"solido","familia":"componente_herramienta"}'::jsonb)
on conflict (id) do update set nombre=excluded.nombre,descripcion=excluded.descripcion,origen=excluded.origen,categoria=excluded.categoria,propiedades_fisicas=excluded.propiedades_fisicas;

insert into public.items_game (item_id,tipo,max_stack,propiedades,categoria_clave)
values
('c1000000-0000-4000-8000-000000000001','recurso',64,'{"material":"hierro","estado":"mineral"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000002','recurso',64,'{"material":"cobre","estado":"mineral"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000003','recurso',64,'{"material":"carbon","estado":"sin_procesar","combustible":false}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000004','recurso',64,'{"material":"hierro","estado":"lingote"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000005','recurso',64,'{"material":"cobre","estado":"lingote"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000006','recurso',20,'{"material":"hierro","parte":"punta_hacha"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000007','recurso',20,'{"material":"hierro","parte":"punta_azada"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000008','recurso',20,'{"material":"hierro","parte":"punta_pala"}','materiales_minerales'),
('c1000000-0000-4000-8000-000000000009','recurso',20,'{"material":"hierro","parte":"punta_pico"}','materiales_minerales')
on conflict (item_id) do update set tipo=excluded.tipo,max_stack=excluded.max_stack,propiedades=excluded.propiedades,categoria_clave=excluded.categoria_clave;

insert into public.recetas_game
(id,nombre,descripcion,categoria,ingredientes,resultado,propiedades,desbloqueada_por_defecto)
values
('c2000000-0000-4000-8000-000000000001','Fundir hierro','Funde mineral de hierro con carbón procesado para obtener un lingote.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000001","cantidad":2},{"item_id":"5a44aec9-ee3e-49f1-af35-c6d5d40b850f","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000004","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"fundicion"}',true),
('c2000000-0000-4000-8000-000000000002','Fundir cobre','Funde mineral de cobre con carbón procesado para obtener un lingote.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000002","cantidad":2},{"item_id":"5a44aec9-ee3e-49f1-af35-c6d5d40b850f","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000005","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"fundicion"}',true),
('c2000000-0000-4000-8000-000000000003','Forjar punta de hacha','Da forma a un lingote de hierro para crear una hoja de hacha.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000004","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000006","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"forjado"}',true),
('c2000000-0000-4000-8000-000000000004','Forjar punta de azada','Da forma a un lingote de hierro para crear una hoja de azada.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000004","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000007","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"forjado"}',true),
('c2000000-0000-4000-8000-000000000005','Forjar punta de pala','Da forma a un lingote de hierro para crear una hoja de pala.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000004","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000008","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"forjado"}',true),
('c2000000-0000-4000-8000-000000000006','Forjar punta de pico','Da forma a un lingote de hierro para crear una cabeza de pico.','metalurgia','[{"item_id":"c1000000-0000-4000-8000-000000000004","cantidad":1}]','{"item_id":"c1000000-0000-4000-8000-000000000009","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"forjado"}',true),
('c2000000-0000-4000-8000-000000000007','Montar hacha de hierro','Monta una punta de hierro sobre un mango de madera.','herramienta','[{"item_id":"c1000000-0000-4000-8000-000000000006","cantidad":1},{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2}]','{"item_id":"a1200000-0000-4000-8000-000000000005","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"montaje"}',true),
('c2000000-0000-4000-8000-000000000008','Montar azada de hierro','Monta una punta de hierro sobre un mango de madera.','herramienta','[{"item_id":"c1000000-0000-4000-8000-000000000007","cantidad":1},{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2}]','{"item_id":"a1200000-0000-4000-8000-000000000002","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"montaje"}',true),
('c2000000-0000-4000-8000-000000000009','Montar pala de hierro','Monta una punta de hierro sobre un mango de madera.','herramienta','[{"item_id":"c1000000-0000-4000-8000-000000000008","cantidad":1},{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2}]','{"item_id":"a1200000-0000-4000-8000-000000000006","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"montaje"}',true),
('c2000000-0000-4000-8000-000000000010','Montar pico de hierro','Monta una punta de hierro sobre un mango de madera.','herramienta','[{"item_id":"c1000000-0000-4000-8000-000000000009","cantidad":1},{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2}]','{"item_id":"a1200000-0000-4000-8000-000000000007","cantidad":1}','{"estacion":"forja","edificio_id":"forja","tipo_proceso":"montaje"}',true)
on conflict (id) do update set nombre=excluded.nombre,descripcion=excluded.descripcion,categoria=excluded.categoria,ingredientes=excluded.ingredientes,resultado=excluded.resultado,propiedades=excluded.propiedades,desbloqueada_por_defecto=excluded.desbloqueada_por_defecto;
