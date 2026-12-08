-- Traslada la fundición y preparación de combustible al horno de la Forja.
-- La Forja conserva el trabajo de metal: forjar componentes y montar herramientas.
update public.recetas_game
set propiedades = coalesce(propiedades, '{}'::jsonb) || jsonb_build_object(
  'estacion', 'horno',
  'edificio_id', 'horno'
),
updated_at = now()
where id in (
  'c2000000-0000-4000-8000-000000000001', -- Fundir hierro
  'c2000000-0000-4000-8000-000000000002', -- Fundir cobre
  'c2000000-0000-4000-8000-000000000011'  -- Preparar carbón
);
