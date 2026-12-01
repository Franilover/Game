insert into public.dones_categorias
    (tipo_id, clave, nombre, referencia_tipo, referencia_id, orden, activo)
select
    'oris',
    'oris:' || o.id::text,
    o.nombre,
    'oris',
    o.id::text,
    o.orden,
    true
from public.oris o
on conflict (tipo_id, clave) do update
set nombre = excluded.nombre,
    referencia_tipo = excluded.referencia_tipo,
    referencia_id = excluded.referencia_id,
    orden = excluded.orden,
    activo = true,
    actualizado_en = now();
