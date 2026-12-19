-- Añade cerveza y vino como productos propios de la Taberna.
-- Ambos son consumibles con una recuperación moderada de resistencia.

WITH nuevos_items(nombre, descripcion, descripcion_detallada) AS (
    VALUES
      (
        'Cerveza',
        'Una cerveza de elaboración local, servida fresca en la Taberna.',
        'Bebida fermentada de sabor intenso y espuma ligera. La Taberna la sirve en porciones individuales; al consumirla, recupera una pequeña cantidad de resistencia.'
      ),
      (
        'Vino',
        'Un vino de mesa elaborado con fruta fermentada y reservado para acompañar las comidas.',
        'Bebida fermentada que se sirve en una copa. Es más costosa que la cerveza y ayuda a recuperar un poco más de resistencia.'
      )
)
INSERT INTO public.items (nombre, descripcion, descripcion_detallada, origen, publicado)
SELECT
    n.nombre,
    n.descripcion,
    n.descripcion_detallada,
    'Artificial',
    false
FROM nuevos_items n
WHERE NOT EXISTS (
    SELECT 1
    FROM public.items existente
    WHERE lower(btrim(existente.nombre)) = lower(btrim(n.nombre))
);

WITH productos(nombre, tipo, max_stack, categoria_clave, propiedades) AS (
    VALUES
      (
        'Cerveza',
        'recurso',
        16,
        'alimentos_bebidas',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'stamina', 'magnitud', 8)
            ),
            'permitido', true
          ),
          'precio_compra', 7,
          'origen_comercial', 'taberna'
        )
      ),
      (
        'Vino',
        'recurso',
        16,
        'alimentos_bebidas',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'stamina', 'magnitud', 10)
            ),
            'permitido', true
          ),
          'precio_compra', 12,
          'origen_comercial', 'taberna'
        )
      )
)
INSERT INTO public.items_game (item_id, tipo, max_stack, propiedades, categoria_clave)
SELECT
    i.id,
    p.tipo,
    p.max_stack,
    p.propiedades,
    p.categoria_clave
FROM productos p
JOIN public.items i
  ON lower(btrim(i.nombre)) = lower(btrim(p.nombre))
ON CONFLICT (item_id) DO UPDATE
SET
    tipo = EXCLUDED.tipo,
    max_stack = EXCLUDED.max_stack,
    propiedades = EXCLUDED.propiedades,
    categoria_clave = EXCLUDED.categoria_clave,
    updated_at = now();
