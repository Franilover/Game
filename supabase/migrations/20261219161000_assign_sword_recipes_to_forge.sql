-- Las dos recetas de espada existentes también se fabrican en la Forja.
-- Antes tenían propiedades vacías, por lo que la agenda de Bruna no las encontraba.
UPDATE public.recetas_game
SET propiedades = COALESCE(propiedades, '{}'::jsonb) || jsonb_build_object(
        'estacion', 'forja',
        'edificio_id', 'forja',
        'tipo_proceso', 'montaje',
        'actividad_clave', 'forjar'
    ),
    updated_at = now()
WHERE id IN (
    'c92a5a28-3820-42f2-9f8e-31937035d55a'::uuid,
    'd8c2d9a0-37c7-4879-86ca-a033450ea152'::uuid
)
AND (
    lower(COALESCE(propiedades->>'edificio_id', '')) <> 'forja'
    OR lower(COALESCE(propiedades->>'actividad_clave', '')) <> 'forjar'
);
