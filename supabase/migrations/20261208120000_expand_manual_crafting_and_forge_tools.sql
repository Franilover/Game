-- Amplía la fabricación manual y prepara herramientas de hierro para la Forja.
-- Los materiales se limitan a recursos que ya existen en el catálogo del juego.

insert into public.recetas_game
  (id, nombre, descripcion, categoria, ingredientes, resultado, propiedades, desbloqueada_por_defecto)
values
  ('a3000000-0000-4000-8000-000000000001', 'Hacha de Madera', 'Herramienta básica para trabajar madera.', 'herramienta',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":3},{"item_id":"0117d138-51ff-4b1b-a317-f8318bf161fa","cantidad":2}]'::jsonb,
   '{"item_id":"d52af1c1-4961-45c2-8e0b-e2934921605d","cantidad":1}'::jsonb, '{"estacion":"mano"}'::jsonb, true),
  ('a3000000-0000-4000-8000-000000000002', 'Hacha de Piedra', 'Herramienta resistente para trabajar madera.', 'herramienta',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2},{"item_id":"0117d138-51ff-4b1b-a317-f8318bf161fa","cantidad":3}]'::jsonb,
   '{"item_id":"0f24ecda-e945-4d91-ad99-9f249905bdab","cantidad":1}'::jsonb, '{"estacion":"mano"}'::jsonb, true),
  ('a3000000-0000-4000-8000-000000000003', 'Azada de Madera', 'Herramienta básica para trabajar la tierra.', 'herramienta',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":3},{"item_id":"0117d138-51ff-4b1b-a317-f8318bf161fa","cantidad":2}]'::jsonb,
   '{"item_id":"d719318b-b80e-4f67-a681-a086e09781d9","cantidad":1}'::jsonb, '{"estacion":"mano"}'::jsonb, true),
  ('a3000000-0000-4000-8000-000000000004', 'Azada de Piedra', 'Herramienta resistente para trabajar la tierra.', 'herramienta',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":2},{"item_id":"0117d138-51ff-4b1b-a317-f8318bf161fa","cantidad":3}]'::jsonb,
   '{"item_id":"95dfeb14-fd40-4ec7-b594-05378b5784a4","cantidad":1}'::jsonb, '{"estacion":"mano"}'::jsonb, true),
  ('a3000000-0000-4000-8000-000000000005', 'Arco de Madera', 'Arma sencilla para ataques a distancia.', 'arma',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":4}]'::jsonb,
   '{"item_id":"f6ff34b6-035b-4cf7-9d46-d1534801c4d6","cantidad":1}'::jsonb, '{"estacion":"mano"}'::jsonb, true),
  ('a3000000-0000-4000-8000-000000000006', 'Flechas de Madera', 'Cuatro flechas sencillas.', 'arma',
   '[{"item_id":"768a51e5-e34b-4f11-92e7-a6e7dd3bf55c","cantidad":1}]'::jsonb,
   '{"item_id":"762ed13c-763e-4032-b45f-308308823633","cantidad":4}'::jsonb, '{"estacion":"mano"}'::jsonb, true)
on conflict (id) do update set
  nombre = excluded.nombre,
  descripcion = excluded.descripcion,
  categoria = excluded.categoria,
  ingredientes = excluded.ingredientes,
  resultado = excluded.resultado,
  propiedades = excluded.propiedades,
  desbloqueada_por_defecto = excluded.desbloqueada_por_defecto,
  updated_at = now();

update public.items_game
set propiedades = propiedades || '{"durabilidad":40,"herramienta_recoleccion":{"tipo":"azada","nivel":1}}'::jsonb
where item_id = 'd719318b-b80e-4f67-a681-a086e09781d9';

update public.items_game
set propiedades = propiedades || '{"durabilidad":80,"herramienta_recoleccion":{"tipo":"azada","nivel":2}}'::jsonb
where item_id = '95dfeb14-fd40-4ec7-b594-05378b5784a4';

update public.items_game
set propiedades = propiedades || '{"durabilidad":40}'::jsonb
where item_id = 'd52af1c1-4961-45c2-8e0b-e2934921605d';

update public.items_game
set propiedades = propiedades || '{"durabilidad":80}'::jsonb
where item_id = '0f24ecda-e945-4d91-ad99-9f249905bdab';

update public.items_game
set propiedades = propiedades || '{"municion":{"tipo":"flecha","material":"madera"}}'::jsonb
where item_id = '762ed13c-763e-4032-b45f-308308823633';
