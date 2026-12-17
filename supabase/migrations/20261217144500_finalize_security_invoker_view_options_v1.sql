-- CREATE OR REPLACE VIEW restablece opciones de vista; fijar el modo invoker al final.
BEGIN;
ALTER VIEW public.v_capacidad_y_ramas_v2 SET (security_invoker = true);
ALTER VIEW public.v_eventos_sin_trama SET (security_invoker = true);
ALTER VIEW public.v_lectura_disposicion_v2 SET (security_invoker = true);
ALTER VIEW public.v_trama_cobertura_libros SET (security_invoker = true);
ALTER VIEW public.v_trama_linea_tiempo SET (security_invoker = true);
ALTER VIEW public.v_tramas_resumen SET (security_invoker = true);
COMMIT;