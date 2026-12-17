-- Fija el search_path de funciones sin resolucion dinamica de esquemas.
BEGIN;
ALTER FUNCTION public.actualizar_etapa_dominio()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.auditar_integridad_transiciones_opticas_garlia_v1()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.set_updated_at()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.set_updated_at_combos()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.update_updated_at()
  SET search_path = pg_catalog, public, pg_temp;
COMMIT;