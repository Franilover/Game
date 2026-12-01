-- Dones: effect allowlist for the first runtime slice and categories sourced from the canonical element catalog.

insert into public.dones_efectos_registro
    (clave, familia, nombre, descripcion, esquema_parametros, version_contrato, activo)
values
    ('danio_directo', 'combate', 'Daño directo',
     'Aplica daño a una entidad válida mediante el resolvedor de combate del juego.',
     '{"required":["cantidad"],"properties":{"cantidad":{"type":"integer","minimum":1}}}'::jsonb, 1, true),
    ('curacion_directa', 'vital', 'Curación directa',
     'Restaura salud de una entidad viva; si no se indica objetivo, actúa sobre el personaje.',
     '{"required":["cantidad"],"properties":{"cantidad":{"type":"integer","minimum":1}}}'::jsonb, 1, true),
    ('restaurar_eterium', 'eterium', 'Restaurar Eterium',
     'Restaura Eterium del personaje mediante el runtime vital existente.',
     '{"required":["cantidad"],"properties":{"cantidad":{"type":"integer","minimum":1}}}'::jsonb, 1, true)
on conflict (clave) do update
set familia = excluded.familia, nombre = excluded.nombre,
    descripcion = excluded.descripcion, esquema_parametros = excluded.esquema_parametros,
    version_contrato = excluded.version_contrato, activo = excluded.activo, actualizado_en = now();

insert into public.dones_categorias
    (tipo_id, clave, nombre, referencia_tipo, referencia_id, orden, activo)
select 'elementales', 'elemento:' || e.id::text, e.nombre, 'elemento', e.id::text, e.numero_atomico, true
from public.elementos e
on conflict (tipo_id, clave) do update
set nombre = excluded.nombre, referencia_tipo = excluded.referencia_tipo,
    referencia_id = excluded.referencia_id, orden = excluded.orden, activo = true, actualizado_en = now();

create index if not exists idx_dones_aprendidos_don_personaje
    on public.dones_aprendidos(don_id, personaje_instancia_id, estado);

drop policy if exists dones_catalogo_read_published on public.dones_catalogo;
create policy dones_catalogo_read_published on public.dones_catalogo
for select to authenticated using (
    estado = 'publicado'
    and (
        visibilidad <> 'oculta'
        or exists (
            select 1
            from public.dones_aprendidos a
            join public.personajes_instancias p on p.id = a.personaje_instancia_id
            where a.don_id = public.dones_catalogo.id
              and a.estado = 'aprendido'
              and p.propietario_id = (select auth.uid())
        )
    )
);

drop policy if exists dones_composicion_read on public.dones_composicion;
create policy dones_composicion_read on public.dones_composicion
for select to authenticated using (
    exists (
        select 1
        from public.dones_catalogo d
        where d.id = public.dones_composicion.don_id
          and d.estado = 'publicado'
          and (
              d.visibilidad <> 'oculta'
              or exists (
                  select 1
                  from public.dones_aprendidos a
                  join public.personajes_instancias p on p.id = a.personaje_instancia_id
                  where a.don_id = d.id
                    and a.estado = 'aprendido'
                    and p.propietario_id = (select auth.uid())
              )
          )
    )
);
