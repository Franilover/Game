-- Protect shared authoring/catalog tables.
-- Direct CRUD is reserved for authenticated administrators.
-- Public runtime paths use dedicated RPCs and remain unchanged.

BEGIN;

DO $security$
DECLARE
    v_table text;
BEGIN
    FOREACH v_table IN ARRAY ARRAY[
        'energia_verbos_v2',
        'figuras_runicas_v1',
        'formas_energia_v2',
        'garumi_arquetipo_tendencias',
        'garumi_arquetipos_combate',
        'garumi_dones_habilidades_asignaciones',
        'garumi_dones_habilidades_catalogo',
        'garumi_elemento_ventaja_reglas',
        'garumi_elemento_ventajas_innatas',
        'garumi_estadisticas_combate',
        'garumi_estados_combate',
        'garumi_evolucion_acceso',
        'garumi_habilidades_por_elemento',
        'geografia_geometria_entidades_v1',
        'geografia_geometria_vertices_v1',
        'geografia_geometrias_v1',
        'geografia_mundos_v1',
        'iums_anim_config',
        'iums_combinaciones_emergentes',
        'ramas_triple_v2',
        'reacciones_visuales_particulas',
        'tipos_runas',
        'trama_capitulos',
        'trama_eventos',
        'trama_personajes',
        'trama_relaciones',
        'tramas',
        'tramas_tipos'
    ]
    LOOP
        EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', v_table);
        EXECUTE format(
            'CREATE POLICY %I ON public.%I FOR ALL TO authenticated USING (public.es_admin_v1()) WITH CHECK (public.es_admin_v1())',
            'admin_all_' || v_table,
            v_table
        );
        EXECUTE format('REVOKE ALL PRIVILEGES ON TABLE public.%I FROM anon', v_table);
        -- TRUNCATE is not governed by RLS, so it must be removed explicitly.
        EXECUTE format(
            'REVOKE TRUNCATE, REFERENCES, TRIGGER, MAINTAIN ON TABLE public.%I FROM authenticated',
            v_table
        );
    END LOOP;
END
$security$;

-- These SECURITY DEFINER RPCs mutate manuscript chapter order.
-- Keep them available to authenticated admins only, and guard inside the
-- function as well as at the EXECUTE privilege boundary.
CREATE OR REPLACE FUNCTION public.abrir_hueco_en_parte(
    p_parte_id uuid,
    p_orden integer
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
    IF NOT public.es_admin_v1() THEN
        RAISE EXCEPTION 'Permiso denegado: se requiere rol administrador.'
            USING ERRCODE = '42501';
    END IF;

    UPDATE public.capitulos
    SET orden_capitulo = orden_capitulo + 1
    WHERE parte_id = p_parte_id
      AND orden_capitulo >= p_orden;
END;
$function$;

CREATE OR REPLACE FUNCTION public.renumerar_capitulos_parte(
    p_parte_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'pg_temp'
AS $function$
BEGIN
    IF NOT public.es_admin_v1() THEN
        RAISE EXCEPTION 'Permiso denegado: se requiere rol administrador.'
            USING ERRCODE = '42501';
    END IF;

    UPDATE public.capitulos AS c
    SET orden_capitulo = sub.nuevo_orden
    FROM (
        SELECT
            c2.id,
            ROW_NUMBER() OVER (ORDER BY c2.orden_capitulo, c2.created_at) AS nuevo_orden
        FROM public.capitulos AS c2
        WHERE c2.parte_id = p_parte_id
    ) AS sub
    WHERE c.id = sub.id;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.abrir_hueco_en_parte(uuid, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.abrir_hueco_en_parte(uuid, integer) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.renumerar_capitulos_parte(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.renumerar_capitulos_parte(uuid) TO authenticated, service_role;

COMMIT;
