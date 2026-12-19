-- Bruna's production routine is "forjar". Give every canonical iron-tool
-- forging and assembly recipe the same activity key used by the NPC schedule.
UPDATE public.recetas_game
SET propiedades = jsonb_set(
        COALESCE(propiedades, '{}'::jsonb),
        '{actividad_clave}',
        to_jsonb('forjar'::text),
        true
    ),
    updated_at = now()
WHERE id IN (
    'c2000000-0000-4000-8000-000000000003',
    'c2000000-0000-4000-8000-000000000004',
    'c2000000-0000-4000-8000-000000000005',
    'c2000000-0000-4000-8000-000000000006',
    'c2000000-0000-4000-8000-000000000007',
    'c2000000-0000-4000-8000-000000000008',
    'c2000000-0000-4000-8000-000000000009',
    'c2000000-0000-4000-8000-000000000010'
)
AND lower(COALESCE(propiedades->>'edificio_id', '')) = 'forja'
AND lower(COALESCE(propiedades->>'actividad_clave', '')) <> 'forjar';
