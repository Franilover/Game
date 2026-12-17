-- Endurece vistas expuestas y protege el contenido editorial de libros/capitulos.
-- Supabase es la autoridad; Godot conserva sus contratos runtime.

BEGIN;

-- Vistas ejecutadas con permisos/RLS del usuario que consulta.
ALTER VIEW public.capitulos_con_numero SET (security_invoker = true);
ALTER VIEW public.dones_catalogo_visible SET (security_invoker = true);
ALTER VIEW public.v_capacidad_y_ramas_v2 SET (security_invoker = true);
ALTER VIEW public.v_eventos_sin_trama SET (security_invoker = true);
ALTER VIEW public.v_garudex_fichas_v1 SET (security_invoker = true);
ALTER VIEW public.v_garumi_catalogo_numerado_v1 SET (security_invoker = true);
ALTER VIEW public.v_garumi_movimientos_desbloqueo_v1 SET (security_invoker = true);
ALTER VIEW public.v_iums_catalogo_v1 SET (security_invoker = true);
ALTER VIEW public.v_lectura_disposicion_v2 SET (security_invoker = true);
ALTER VIEW public.v_trama_cobertura_libros SET (security_invoker = true);
ALTER VIEW public.v_trama_linea_tiempo SET (security_invoker = true);
ALTER VIEW public.v_tramas_resumen SET (security_invoker = true);

-- Vistas de edicion/diagnostico: solo administradores autenticados.
CREATE OR REPLACE VIEW public.v_capacidad_y_ramas_v2 AS
 SELECT t.id AS triple_id, t.energia_ausente_id, t.capacidad_generica,
    t.capacidad_descripcion, t.limite, r.id AS rama_id, v.nombre AS via_nombre,
    r.es_principal, r.forma_base, r.descripcion AS rama_descripcion, r.estado AS rama_estado
   FROM public.energias_triples_v2 t
     LEFT JOIN public.ramas_triple_v2 r ON r.triple_id = t.id
     LEFT JOIN public.vias_canalizacion v ON v.id = r.via_id
  WHERE public.es_admin_v1()
  ORDER BY t.id, r.es_principal DESC, r.id;

CREATE OR REPLACE VIEW public.v_eventos_sin_trama AS
 SELECT em.id, em.dia_absoluto, em.titulo, r.nombre AS reino_nombre
   FROM public.eventos_mundo em
     LEFT JOIN public.trama_eventos te ON te.evento_id = em.id
     LEFT JOIN public.reinos r ON r.id = em.reino_id
  WHERE public.es_admin_v1() AND te.evento_id IS NULL
  ORDER BY em.dia_absoluto;

CREATE OR REPLACE VIEW public.v_lectura_disposicion_v2 AS
 SELECT c.id AS disposicion_id, c.triple_id, c.topologia, c.energias, t.limite,
    ( SELECT string_agg((initcap(ev.energia_id) || ' '::text) || ev.verbo, ', '::text ORDER BY (array_position(c.energias, ev.energia_id)))
        FROM public.energia_verbos_v2 ev WHERE ev.energia_id = ANY (c.energias)) AS verbos,
    CASE
      WHEN c.es_fila THEN 'fila'::text
      WHEN c.es_anillo AND c.tiene_reciprocidad AND NOT c.tiene_ramificacion THEN 'anillo (lazo Eter-Garin)'::text
      WHEN c.es_anillo AND NOT c.tiene_ramificacion THEN 'anillo'::text
      WHEN c.tiene_ciclo AND c.tiene_ramificacion AND NOT c.tiene_convergencia THEN 'ciclo con salida (anillo + reparte)'::text
      WHEN c.tiene_convergencia AND c.tiene_ramificacion AND c.tiene_reciprocidad THEN 'estructural (concentra + reparte) con lazo Eter-Garin'::text
      WHEN c.tiene_convergencia AND c.tiene_ramificacion THEN 'estructural (concentra + reparte)'::text
      WHEN c.tiene_convergencia AND c.tiene_reciprocidad THEN 'concentra (lazo Eter-Garin)'::text
      WHEN c.tiene_convergencia THEN 'concentra'::text
      WHEN c.tiene_ramificacion AND c.tiene_reciprocidad THEN 'reparte (lazo Eter-Garin)'::text
      WHEN c.tiene_ramificacion THEN 'reparte'::text
      ELSE c.topologia
    END AS forma_base,
    c.via_id, g.nombre AS apodo, g.epiteto AS apodo_epiteto, c.descripcion,
    c.condicion_estabilidad, c.falla_resultado, c.estado
   FROM public.configuraciones_energia_v2 c
     LEFT JOIN public.energias_triples_v2 t ON t.id = c.triple_id
     LEFT JOIN public.grupos_configuracion_energia_v2 g ON g.id = c.grupo_id
  WHERE public.es_admin_v1();

CREATE OR REPLACE VIEW public.v_trama_cobertura_libros AS
 SELECT t.id AS trama_id, t.nombre AS trama_nombre, l.id AS libro_id, l.titulo AS libro_titulo,
    c.id AS capitulo_id, c.titulo_capitulo, c.orden AS orden_capitulo, tc.rol AS rol_en_capitulo
   FROM public.tramas t
     JOIN public.trama_capitulos tc ON tc.trama_id = t.id
     JOIN public.capitulos c ON c.id = tc.capitulo_id
     LEFT JOIN public.libros l ON l.id = c.libro_id
  WHERE public.es_admin_v1()
  ORDER BY t.nombre, l.titulo, c.orden;

CREATE OR REPLACE VIEW public.v_trama_linea_tiempo AS
 SELECT t.id AS trama_id, t.nombre AS trama_nombre, t.estado AS trama_estado,
    em.id AS evento_id, em.dia_absoluto, em.titulo AS evento_titulo,
    em.descripcion AS evento_descripcion, te.rol AS rol_en_trama,
    te.orden AS orden_narrativo, r.nombre AS reino_nombre
   FROM public.tramas t
     JOIN public.trama_eventos te ON te.trama_id = t.id
     JOIN public.eventos_mundo em ON em.id = te.evento_id
     LEFT JOIN public.reinos r ON r.id = em.reino_id
  WHERE public.es_admin_v1()
  ORDER BY t.nombre, em.dia_absoluto;

CREATE OR REPLACE VIEW public.v_tramas_resumen AS
 SELECT t.id, t.nombre, t.tipo, t.estado, t.prioridad, r.nombre AS reino_nombre,
    tp.nombre AS trama_padre_nombre,
    ( SELECT count(*) FROM public.trama_eventos te WHERE te.trama_id = t.id) AS total_eventos,
    ( SELECT count(*) FROM public.trama_personajes tpj WHERE tpj.trama_id = t.id) AS total_personajes,
    ( SELECT count(*) FROM public.trama_capitulos tc WHERE tc.trama_id = t.id) AS total_capitulos,
    t.dia_inicio_estimado, t.dia_fin_estimado
   FROM public.tramas t
     LEFT JOIN public.reinos r ON r.id = t.reino_id
     LEFT JOIN public.tramas tp ON tp.id = t.trama_padre_id
  WHERE public.es_admin_v1()
  ORDER BY t.prioridad, t.nombre;

REVOKE SELECT ON public.v_capacidad_y_ramas_v2 FROM anon;
REVOKE SELECT ON public.v_eventos_sin_trama FROM anon;
REVOKE SELECT ON public.v_lectura_disposicion_v2 FROM anon;
REVOKE SELECT ON public.v_trama_cobertura_libros FROM anon;
REVOKE SELECT ON public.v_trama_linea_tiempo FROM anon;
REVOKE SELECT ON public.v_tramas_resumen FROM anon;

-- RLS invoker requiere permisos de lectura directos para evaluar las politicas.
GRANT SELECT ON public.dones_catalogo TO authenticated;

-- Tablas editoriales: solo lectura de contenido publicado y escritura administrativa.
ALTER TABLE public.capitulos ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.libros ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.partes_libro ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.capitulos, public.libros, public.partes_libro FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.capitulos, public.libros, public.partes_libro TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.capitulos, public.libros, public.partes_libro TO authenticated;
GRANT ALL PRIVILEGES ON TABLE public.capitulos, public.libros, public.partes_libro TO service_role;

DROP POLICY IF EXISTS "Admin Full Access" ON public.capitulos;
DROP POLICY IF EXISTS "Admin full access on capitulos" ON public.capitulos;
DROP POLICY IF EXISTS "Autenticados pueden editar capitulos" ON public.capitulos;
DROP POLICY IF EXISTS "Autenticados pueden leer todos los capitulos" ON public.capitulos;
DROP POLICY IF EXISTS "Lectura pública de capítulos" ON public.capitulos;
DROP POLICY IF EXISTS "Publico puede leer capitulos publicados" ON public.capitulos;
DROP POLICY IF EXISTS admin_universal_all_access ON public.capitulos;
CREATE POLICY capitulos_admin_manage ON public.capitulos FOR ALL TO authenticated
 USING (public.es_admin_v1()) WITH CHECK (public.es_admin_v1());
CREATE POLICY capitulos_read_published ON public.capitulos FOR SELECT TO anon, authenticated
 USING (visibilidad = 'publico' OR (visibilidad = 'programado' AND fecha_publicacion IS NOT NULL AND fecha_publicacion <= CURRENT_DATE));

DROP POLICY IF EXISTS "Admin Full Access" ON public.libros;
DROP POLICY IF EXISTS "Admin full access on libros" ON public.libros;
DROP POLICY IF EXISTS "Autenticados pueden editar libros" ON public.libros;
DROP POLICY IF EXISTS "Autenticados pueden leer todos los libros" ON public.libros;
DROP POLICY IF EXISTS "Publico puede leer libros publicados" ON public.libros;
DROP POLICY IF EXISTS "Solo Franilover puede modificar" ON public.libros;
DROP POLICY IF EXISTS admin_universal_all_access ON public.libros;
DROP POLICY IF EXISTS libros_publicos_legibles ON public.libros;
CREATE POLICY libros_admin_manage ON public.libros FOR ALL TO authenticated
 USING (public.es_admin_v1()) WITH CHECK (public.es_admin_v1());
CREATE POLICY libros_read_published ON public.libros FOR SELECT TO anon, authenticated
 USING (visibilidad = 'publico' OR (visibilidad = 'programado' AND fecha_publicacion IS NOT NULL AND fecha_publicacion <= CURRENT_DATE));

DROP POLICY IF EXISTS "Admin full access on partes_libro" ON public.partes_libro;
DROP POLICY IF EXISTS "Autenticados pueden editar partes" ON public.partes_libro;
DROP POLICY IF EXISTS "Autenticados pueden leer partes" ON public.partes_libro;
DROP POLICY IF EXISTS admin_universal_all_access_partes ON public.partes_libro;
CREATE POLICY partes_libro_admin_manage ON public.partes_libro FOR ALL TO authenticated
 USING (public.es_admin_v1()) WITH CHECK (public.es_admin_v1());
CREATE POLICY partes_libro_read_published ON public.partes_libro FOR SELECT TO anon, authenticated
 USING (
   EXISTS (
     SELECT 1 FROM public.libros l
      WHERE l.id = partes_libro.libro_id
        AND (l.visibilidad = 'publico' OR (l.visibilidad = 'programado'
          AND l.fecha_publicacion IS NOT NULL AND l.fecha_publicacion <= CURRENT_DATE))
   )
 );

COMMIT;
