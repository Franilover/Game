insert into public.dones_efectos_registro
    (clave, familia, nombre, descripcion, esquema_parametros, version_contrato, activo)
values
    ('escudo_temporal', 'defensa', 'Escudo temporal',
     'Reduce el daño recibido durante la duración configurada por el efecto.',
     '{"required":["reduccion_porcentaje"],"properties":{"reduccion_porcentaje":{"type":"integer","minimum":1,"maximum":90}}}'::jsonb,
     1, true)
on conflict (clave) do update
set familia = excluded.familia,
    nombre = excluded.nombre,
    descripcion = excluded.descripcion,
    esquema_parametros = excluded.esquema_parametros,
    version_contrato = excluded.version_contrato,
    activo = excluded.activo,
    actualizado_en = now();
