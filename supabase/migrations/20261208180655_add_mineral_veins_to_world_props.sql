-- Vetas minerales recolectables usando el sistema existente de props_game/WorldProp.
-- La representación visual reutiliza los sprites minerales ya incorporados al proyecto.
insert into public.props_game (
    id, clave, nombre, tipo, activo, orden, peso, escala, offset_x, offset_y,
    bioma_id, ecosistema_id, habitat_id, item_id, propiedades
) values
(
    'c3000000-0000-4000-8000-000000000001',
    'veta_hierro_montana',
    'Veta de hierro',
    'recurso',
    true,
    900,
    0.45,
    1.35,
    0,
    0,
    'c2ff5a5d-6727-4a94-a19d-3921f52bdfc7',
    '6dd0a416-b88c-4377-82aa-bdfb17570166',
    'e85bd5c5-0cf1-42a1-9d1c-7d1b673caac2',
    'c1000000-0000-4000-8000-000000000001',
    '{
      "asset_path": "res://assets/art/items/Minerales/Mineral Hierro.png",
      "item_id": "c1000000-0000-4000-8000-000000000001",
      "recolectable": true,
      "recoleccion": {"cantidad": 1},
      "herramienta_recoleccion": {"tipo": "pico", "nivel": 2}
    }'::jsonb
),
(
    'c3000000-0000-4000-8000-000000000002',
    'veta_cobre_desierto_pedregoso',
    'Veta de cobre',
    'recurso',
    true,
    901,
    0.6,
    1.3,
    0,
    0,
    'bba5ce6d-a6b5-4536-b9ec-63777a580c07',
    'a16a136a-e9a9-46e7-98da-ab0bb9738ef0',
    '72849104-3aa8-45af-998a-b6d6fe78988b',
    'c1000000-0000-4000-8000-000000000002',
    '{
      "asset_path": "res://assets/art/items/Minerales/Mineral Cobre.png",
      "item_id": "c1000000-0000-4000-8000-000000000002",
      "recolectable": true,
      "recoleccion": {"cantidad": 1},
      "herramienta_recoleccion": {"tipo": "pico", "nivel": 2}
    }'::jsonb
),
(
    'c3000000-0000-4000-8000-000000000003',
    'veta_carbon_tundra',
    'Veta de carbón',
    'recurso',
    true,
    902,
    0.55,
    1.3,
    0,
    0,
    '81b63b96-02d9-484c-94b2-ed01951dd4ac',
    'dfa7498a-f866-4834-a636-4a5364c119b1',
    '34bcf7a9-7f0c-4d9f-839b-73f6fed281c8',
    'c1000000-0000-4000-8000-000000000003',
    '{
      "asset_path": "res://assets/art/items/Minerales/Mineral Carbon.png",
      "item_id": "c1000000-0000-4000-8000-000000000003",
      "recolectable": true,
      "recoleccion": {"cantidad": 1},
      "herramienta_recoleccion": {"tipo": "pico", "nivel": 1}
    }'::jsonb
)
on conflict (clave) do update set
    nombre = excluded.nombre,
    tipo = excluded.tipo,
    activo = excluded.activo,
    orden = excluded.orden,
    peso = excluded.peso,
    escala = excluded.escala,
    offset_x = excluded.offset_x,
    offset_y = excluded.offset_y,
    bioma_id = excluded.bioma_id,
    ecosistema_id = excluded.ecosistema_id,
    habitat_id = excluded.habitat_id,
    item_id = excluded.item_id,
    propiedades = excluded.propiedades,
    updated_at = now();
