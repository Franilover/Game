insert into public.recetas_game
(id,nombre,descripcion,categoria,ingredientes,resultado,propiedades,desbloqueada_por_defecto)
values
('c2000000-0000-4000-8000-000000000011','Preparar carbón','Procesa el mineral de carbón para obtener carbón utilizable como combustible.','metalurgia',
 '[{"item_id":"c1000000-0000-4000-8000-000000000003","cantidad":2}]',
 '{"item_id":"5a44aec9-ee3e-49f1-af35-c6d5d40b850f","cantidad":1}',
 '{"estacion":"forja","edificio_id":"forja","tipo_proceso":"preparacion_combustible"}',true)
on conflict (id) do update set nombre=excluded.nombre,descripcion=excluded.descripcion,categoria=excluded.categoria,
 ingredientes=excluded.ingredientes,resultado=excluded.resultado,propiedades=excluded.propiedades,
 desbloqueada_por_defecto=excluded.desbloqueada_por_defecto;