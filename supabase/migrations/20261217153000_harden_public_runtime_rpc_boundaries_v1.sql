BEGIN;

ALTER FUNCTION public.get_eterium_runtime_v1()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.get_iums_disponibles()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.get_mundo_inicial_ambiental_v1()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.get_mundo_inicial_ambiental_v2()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.get_mundo_inicial_ambiental_v3()
  SET search_path = pg_catalog, public, pg_temp;
ALTER FUNCTION public.simular_organizacion_ium_v1(jsonb,jsonb,jsonb)
  SET search_path = pg_catalog, public, pg_temp;

REVOKE EXECUTE ON FUNCTION public.get_mundo_inicial_ambiental_v1() FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.get_mundo_inicial_ambiental_v2() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_mundo_inicial_ambiental_v1() TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_mundo_inicial_ambiental_v2() TO authenticated, service_role;

COMMIT;

DO $guard$
DECLARE
  v_definition text;
  v_original text;
  v_replacement text;
BEGIN
  v_definition := pg_get_functiondef(
    'public.simular_organizacion_ium_v1(jsonb,jsonb,jsonb)'::regprocedure
  );

  v_original := $old$
  if jsonb_array_length(coalesce(p_componentes,'[]'::jsonb)) = 0 then
    return jsonb_build_object('estado','entrada_invalida','motivo','organizacion_sin_componentes');
  end if;

  if exists (
$old$;

  v_replacement := $new$
  if jsonb_array_length(coalesce(p_componentes,'[]'::jsonb)) = 0 then
    return jsonb_build_object('estado','entrada_invalida','motivo','organizacion_sin_componentes');
  end if;

  if jsonb_array_length(coalesce(p_componentes,'[]'::jsonb)) > 32 then
    return jsonb_build_object('estado','entrada_invalida','motivo','limite_componentes_superado','limite',32);
  end if;

  if jsonb_array_length(coalesce(p_enlaces,'[]'::jsonb)) > 128 then
    return jsonb_build_object('estado','entrada_invalida','motivo','limite_enlaces_superado','limite',128);
  end if;

  if octet_length(coalesce(p_contexto,'{}'::jsonb)::text) > 4096 then
    return jsonb_build_object('estado','entrada_invalida','motivo','contexto_demasiado_grande','limite_bytes',4096);
  end if;

  if exists (
$new$;

  IF position(v_original IN v_definition) = 0 THEN
    RAISE EXCEPTION 'No se encontró el bloque esperado en simular_organizacion_ium_v1';
  END IF;

  v_definition := replace(v_definition, v_original, v_replacement);
  EXECUTE v_definition;
END
$guard$;
