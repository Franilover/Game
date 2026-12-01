-- Seed a small playable starter set for the Elementales family.
-- The migration is idempotent; all three definitions use registered runtime effects.
do $$
declare
 v_admin uuid; v_fuego uuid; v_agua uuid; v_aire uuid; v_brasa uuid; v_manantial uuid; v_velo uuid;
begin
 select id into v_admin from public.perfiles where rol='admin' order by id limit 1;
 if v_admin is null then raise exception 'admin_profile_missing'; end if;
 insert into public.dones_categorias(tipo_id,clave,nombre,referencia_tipo,orden,activo)
 values ('elementales','propia:fuego','Fuego','propia',900,true),('elementales','propia:agua','Agua','propia',901,true),('elementales','propia:aire','Aire','propia',902,true)
 on conflict (tipo_id,clave) do nothing;
 select id into v_fuego from public.dones_categorias where tipo_id='elementales' and clave='propia:fuego';
 select id into v_agua from public.dones_categorias where tipo_id='elementales' and clave='propia:agua';
 select id into v_aire from public.dones_categorias where tipo_id='elementales' and clave='propia:aire';
 insert into public.dones_catalogo
 (clave,categoria_id,nombre,descripcion,estado,visibilidad,visibilidad_requisitos,version_definicion,modalidad,activacion,coste,condiciones,objetivos,interrupciones,persistencia,requisitos_aprendizaje,creado_por,actualizado_por)
 values
 ('elemental_brasa',v_fuego,'Brasa','Concentra Eterium en una descarga breve de calor que alcanza a un objetivo cercano.','publicado','publica','publicos',1,'dirigida',
 '{"cooldown_s":4,"max_pulsos":1,"intervalo_s":0.5,"primer_pulso_inmediato":true,"duracion_maxima_s":0}',
 '{"modelo":"total","total":12}','{"todos":[{"tipo":"eterium_minimo","valor":12},{"tipo":"objetivo_requerido"}]}',
 '{"seleccion":"automatica","tipo":"enemigo","alcance":180}',
 '{"danio":true,"movimiento":false,"cambio_tipo":true,"cambio_categoria":true,"objetivo_perdido":true,"condiciones_perdidas":true,"cancelacion_manual":true}',
 '{"politica":"reemplazar","max_instancias":1,"alcance":"objetivo"}','{}',v_admin,v_admin),
 ('elemental_manantial',v_agua,'Manantial','Conduce Eterium en un flujo reparador que recupera parte de la salud del propio personaje.','publicado','publica','publicos',1,'instantanea',
 '{"cooldown_s":12,"max_pulsos":1,"intervalo_s":0.5,"primer_pulso_inmediato":true,"duracion_maxima_s":0}',
 '{"modelo":"total","total":15}','{"todos":[{"tipo":"eterium_minimo","valor":15},{"tipo":"jugador_vivo"}]}',
 '{"seleccion":"automatica","tipo":"jugador"}',
 '{"danio":false,"movimiento":false,"cambio_tipo":true,"cambio_categoria":true,"objetivo_perdido":false,"condiciones_perdidas":true,"cancelacion_manual":true}',
 '{"politica":"reemplazar","max_instancias":1,"alcance":"objetivo"}','{}',v_admin,v_admin),
 ('elemental_velo',v_aire,'Velo','Envuelve al personaje en una corriente de aire que amortigua el daño recibido durante unos segundos.','publicado','publica','publicos',1,'instantanea',
 '{"cooldown_s":10,"max_pulsos":1,"intervalo_s":0.5,"primer_pulso_inmediato":true,"duracion_maxima_s":0}',
 '{"modelo":"total","total":12}','{"todos":[{"tipo":"eterium_minimo","valor":12},{"tipo":"jugador_vivo"}]}',
 '{"seleccion":"automatica","tipo":"jugador"}',
 '{"danio":false,"movimiento":false,"cambio_tipo":true,"cambio_categoria":true,"objetivo_perdido":false,"condiciones_perdidas":true,"cancelacion_manual":true}',
 '{"politica":"reemplazar","max_instancias":1,"alcance":"objetivo"}','{}',v_admin,v_admin)
 on conflict (clave) do nothing;
 select id into v_brasa from public.dones_catalogo where clave='elemental_brasa';
 select id into v_manantial from public.dones_catalogo where clave='elemental_manantial';
 select id into v_velo from public.dones_catalogo where clave='elemental_velo';
 delete from public.dones_composicion where don_id in (v_brasa,v_manantial,v_velo);
 insert into public.dones_composicion(don_id,efecto_clave,orden,parametros,objetivo,duracion)
 values (v_brasa,'danio_directo',0,'{"cantidad":12}','{"tipo":"objetivo"}','{}'),
 (v_manantial,'curacion_directa',0,'{"cantidad":8}','{"tipo":"jugador"}','{}'),
 (v_velo,'escudo_temporal',0,'{"reduccion_porcentaje":35}','{"tipo":"jugador"}','{"segundos":5}');
 insert into public.dones_catalogo_auditoria(don_id,administrador_id,accion,version_definicion,cambios)
 select d.id,v_admin,'crear',d.version_definicion,jsonb_build_object('clave',d.clave,'nombre',d.nombre,'estado',d.estado)
 from public.dones_catalogo d where d.clave in ('elemental_brasa','elemental_manantial','elemental_velo')
 and not exists (select 1 from public.dones_catalogo_auditoria a where a.don_id=d.id and a.accion='crear');
 insert into public.dones_catalogo_auditoria(don_id,administrador_id,accion,version_definicion,cambios)
 select d.id,v_admin,'composicion',d.version_definicion,
 (select jsonb_agg(jsonb_build_object('efecto_clave',c.efecto_clave,'parametros',c.parametros,'objetivo',c.objetivo,'duracion',c.duracion) order by c.orden) from public.dones_composicion c where c.don_id=d.id)
 from public.dones_catalogo d where d.clave in ('elemental_brasa','elemental_manantial','elemental_velo')
 and not exists (select 1 from public.dones_catalogo_auditoria a where a.don_id=d.id and a.accion='composicion');
 insert into public.dones_catalogo_auditoria(don_id,categoria_id,administrador_id,accion,version_definicion,cambios)
 select null,c.id,v_admin,'crear_categoria',1,jsonb_build_object('tipo_id',c.tipo_id,'clave',c.clave,'nombre',c.nombre)
 from public.dones_categorias c where c.id in (v_fuego,v_agua,v_aire)
 and not exists (select 1 from public.dones_catalogo_auditoria a where a.categoria_id=c.id and a.accion='crear_categoria');
end $$;
