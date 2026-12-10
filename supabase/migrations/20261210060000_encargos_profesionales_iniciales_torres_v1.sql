do $$
declare
  r record;
  m_id uuid;
begin
  for r in
    select * from (values
      ('encargo_guardia_ruta', 'Verificar el estado del camino', 'Consulta con Liam las condiciones del camino y vuelve con la información para Darven.', 'eab4b01e-a4e6-41eb-961f-7e55f57f040c'::uuid, '6a77034f-3fbc-40fe-9269-3e3ee01a737c'::uuid, 'Guardia', '7eb50782-9b20-486e-b3b7-2e093abcf7b0'::uuid, 'Necesito actualizar el informe de vigilancia. Liam conoce mejor el estado de los caminos; pregúntale qué ha observado y vuelve con esa información.', 20),
      ('encargo_comercio_herramientas', 'Preparar un pedido del taller', 'Pregunta a Bruna qué herramientas puede preparar y vuelve con los detalles para Saira.', 'dac6a98b-abee-4397-9ce6-9753c60edf3e'::uuid, 'a1e9965a-8b05-4991-8b9a-76f5303d1fbd'::uuid, 'Comerciante', 'c84d2653-4244-40f5-a094-d19d14c308a0'::uuid, 'Quiero organizar un pedido de herramientas para los próximos días. Bruna sabrá qué puede preparar; consulta con ella y tráeme los detalles.', 20),
      ('encargo_exploracion_registro', 'Registrar una observación de campo', 'Consulta con Nima qué datos conviene conservar de una observación y vuelve con Liam.', '7eb50782-9b20-486e-b3b7-2e093abcf7b0'::uuid, 'd33dd0ca-350b-411e-90fe-2714287debbb'::uuid, 'Explorador', 'decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd'::uuid, 'Una observación de campo pierde valor si no sabemos qué detalles registrar. Nima puede orientarte; habla con ella y vuelve para que dejemos constancia.', 25),
      ('encargo_herbolario_planta', 'Revisar una planta del vivero', 'Consulta con Nima qué observaciones necesita para estudiar una planta y vuelve con Abel.', 'd3e1db53-4ad5-484d-b4c9-cf64a5210393'::uuid, 'c48f7ebb-240f-4132-b727-adbc4b965e4c'::uuid, 'Herbolario', 'decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd'::uuid, 'Estoy revisando las plantas que cultivamos y quiero registrar mejor sus propiedades. Pregúntale a Nima qué observaciones le serían útiles y vuelve conmigo.', 25),
      ('encargo_investigacion_archivo', 'Dejar constancia de un hallazgo', 'Coordina con Narel el registro de una observación y vuelve con Nima.', 'decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd'::uuid, '0d3654c2-ba67-49a6-b3d4-828901c9ac27'::uuid, 'Investigadora', '734f80a6-fde9-4641-8b84-e16fdb81f3a7'::uuid, 'Quiero que las observaciones recientes queden documentadas correctamente. Habla con Narel para acordar cómo registrarlas y vuelve para revisar el resultado.', 25),
      ('encargo_archivo_contrastar', 'Contrastar un registro de Oris', 'Consulta con Nima si un registro refleja correctamente sus observaciones y vuelve con Narel.', '734f80a6-fde9-4641-8b84-e16fdb81f3a7'::uuid, 'f3e72818-08ae-469e-9074-bfe4e70c1b39'::uuid, 'Archivero', 'decb6ebd-e7d3-45f7-b7ae-5a1f4421cacd'::uuid, 'Antes de incorporar un registro al archivo, quiero confirmar que describe bien lo observado. Nima puede revisarlo; consúltala y vuelve con su valoración.', 25),
      ('encargo_artesano_guardia', 'Revisar herramientas de la Guardia', 'Pregunta a Darven qué herramientas necesitan revisión y vuelve con Bruna.', 'c84d2653-4244-40f5-a094-d19d14c308a0'::uuid, 'caccd62e-15cc-42c8-95cf-684005355e01'::uuid, 'Artesano', 'eab4b01e-a4e6-41eb-961f-7e55f57f040c'::uuid, 'Quiero organizar las próximas reparaciones del taller. Pregúntale a Darven qué herramientas de la Guardia necesitan revisión y vuelve con esa lista.', 25),
      ('encargo_cuidado_plantas', 'Preparar un espacio de cuidado', 'Consulta con Abel qué plantas pueden utilizarse en el espacio de cuidado y vuelve con Mara.', '010f41fd-6c8f-4a1c-bf62-83a8c7939c25'::uuid, '61cb3dad-d7eb-407f-9c74-b2f1d12f5318'::uuid, 'Cuidador', 'd3e1db53-4ad5-484d-b4c9-cf64a5210393'::uuid, 'Estoy preparando mejor el espacio de cuidado. Abel conoce las plantas que tenemos; pregúntale cuáles podrían servir y vuelve para que organicemos el lugar.', 25)
    ) as v(clave,nombre,descripcion,npc_id,institucion_id,profesion,objetivo_personaje_id,texto_oferta,experiencia)
  loop
    select id into m_id from public.misiones_game where clave=r.clave limit 1;
    if m_id is null then
      insert into public.misiones_game (clave,nombre,descripcion,tipo,activo,orden,auto_aceptar)
      values (r.clave,r.nombre,r.descripcion,'profesional',true,200,false)
      returning id into m_id;
    else
      update public.misiones_game
      set nombre=r.nombre, descripcion=r.descripcion, tipo='profesional', activo=true, auto_aceptar=false
      where id=m_id;
    end if;

    delete from public.misiones_objetivos_game
    where mision_id=m_id and clave in ('consulta','regreso');

    insert into public.misiones_objetivos_game
      (id,mision_id,orden,tipo,descripcion,cantidad_requerida,personaje_id,clave,datos,activo)
    values
      (gen_random_uuid(),m_id,1,'hablar_personaje','Consulta con el responsable indicado.',1,r.objetivo_personaje_id,'consulta','{}'::jsonb,true),
      (gen_random_uuid(),m_id,2,'hablar_personaje','Vuelve con quien te encargó el trabajo.',1,r.npc_id,'regreso','{"requiere_objetivo_clave":"consulta"}'::jsonb,true);

    delete from public.misiones_recompensas_game where mision_id=m_id and tipo='experiencia_profesional';
    insert into public.misiones_recompensas_game
      (id,mision_id,orden,tipo,cantidad,datos,activo)
    values
      (gen_random_uuid(),m_id,1,'experiencia_profesional',r.experiencia,
       jsonb_build_object('institucion_id',r.institucion_id,'nombre_profesion',r.profesion),true);

    update public.dialogos_game
    set dialogo=jsonb_set(
      dialogo,
      '{variantes}',
      coalesce(dialogo->'variantes','[]'::jsonb) ||
      jsonb_build_array(jsonb_build_object(
        'clave','oferta_'||r.clave,
        'prioridad',1,
        'lineas',jsonb_build_array(jsonb_build_object('texto',r.texto_oferta,'hablante',(
          select nombre from public.personajes_game where id=r.npc_id
        ))),
        'acciones',jsonb_build_array(
          jsonb_build_object('tipo','aceptar_mision','texto','Aceptar encargo','mision_clave',r.clave),
          jsonb_build_object('tipo','rechazar_mision','texto','Ahora no','mision_clave',r.clave)
        ),
        'requisito',jsonb_build_object('estado','disponible','mision_clave',r.clave)
      )),
      true
    )
    where personaje_id=r.npc_id and clave='principal'
      and not exists (
        select 1 from jsonb_array_elements(coalesce(dialogo->'variantes','[]'::jsonb)) v
        where v->>'clave'='oferta_'||r.clave
      );
  end loop;
end $$;
