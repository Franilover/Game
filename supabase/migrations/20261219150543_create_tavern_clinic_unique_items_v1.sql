-- Artículos propios para la Taberna y la Clínica de Torres.
-- Los preparados se registran como objetos de juego y reutilizan el sistema
-- existente de consumibles (vida, stamina y Eterium).
--
-- Permanecen como borradores del catálogo general hasta completar su ficha
-- física; items_game permite que el runtime y las tiendas los consulten.

WITH nuevos_items(nombre, descripcion, descripcion_detallada) AS (
    VALUES
      (
        'Guiso de hongos',
        'Un guiso espeso preparado con hongos del bosque y hierbas aromáticas. Devuelve fuerzas después de una jornada de trabajo.',
        'La Taberna cocina los hongos recolectados en los alrededores de Torres con hierbas y caldo. Es una comida abundante que ayuda a recuperar salud y resistencia.'
      ),
      (
        'Pastel de manzana',
        'Una porción de masa horneada con manzana, servida como postre en la Taberna.',
        'La manzana se cuece dentro de una masa dulce hasta quedar tierna. Es fácil de transportar y recupera parte de la salud.'
      ),
      (
        'Infusión de pétalos',
        'Una bebida caliente preparada con pétalos aromáticos. Ayuda a recuperar el aliento.',
        'La Taberna prepara esta infusión con pétalos secos y agua caliente. Su efecto es suave y se nota principalmente en la resistencia.'
      ),
      (
        'Ungüento cicatrizante',
        'Un ungüento espeso de uso externo que ayuda a cerrar heridas leves.',
        'La Clínica prepara este ungüento a partir de extractos vegetales concentrados. Se aplica sobre heridas y favorece la recuperación de salud.'
      ),
      (
        'Tónico vigorizante',
        'Un preparado medicinal que ayuda a recuperar la resistencia cuando el cuerpo está agotado.',
        'La Clínica elabora este tónico con componentes vegetales procesados. Se utiliza para recuperar resistencia y continuar con la actividad.'
      ),
      (
        'Ampolla de Eterium',
        'Un preparado concentrado que ayuda a recuperar parte del Eterium gastado.',
        'La Clínica conserva una pequeña dosis de preparado en una ampolla sellada. Está destinada a recuperar una porción de la reserva de Eterium del usuario.'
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
        'Guiso de hongos',
        'recurso',
        16,
        'alimentos_bebidas',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'vida', 'magnitud', 12),
              jsonb_build_object('recurso', 'stamina', 'magnitud', 8)
            ),
            'permitido', true
          ),
          'precio_compra', 12,
          'origen_comercial', 'taberna'
        )
      ),
      (
        'Pastel de manzana',
        'recurso',
        16,
        'alimentos_bebidas',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'vida', 'magnitud', 10)
            ),
            'permitido', true
          ),
          'precio_compra', 10,
          'origen_comercial', 'taberna'
        )
      ),
      (
        'Infusión de pétalos',
        'recurso',
        16,
        'alimentos_bebidas',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'stamina', 'magnitud', 22)
            ),
            'permitido', true
          ),
          'precio_compra', 8,
          'origen_comercial', 'taberna'
        )
      ),
      (
        'Ungüento cicatrizante',
        'recurso',
        8,
        'medicina_preparados',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'vida', 'magnitud', 24)
            ),
            'permitido', true
          ),
          'precio_compra', 20,
          'origen_comercial', 'clinica'
        )
      ),
      (
        'Tónico vigorizante',
        'recurso',
        8,
        'medicina_preparados',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'stamina', 'magnitud', 28)
            ),
            'permitido', true
          ),
          'precio_compra', 18,
          'origen_comercial', 'clinica'
        )
      ),
      (
        'Ampolla de Eterium',
        'recurso',
        8,
        'medicina_preparados',
        jsonb_build_object(
          'uso', jsonb_build_object(
            'tipo', 'consumir',
            'efectos', jsonb_build_array(
              jsonb_build_object('recurso', 'eterium', 'magnitud', 20)
            ),
            'permitido', true
          ),
          'precio_compra', 26,
          'origen_comercial', 'clinica'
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
