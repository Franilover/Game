BEGIN;

CREATE INDEX IF NOT EXISTS idx_personajes_instancias_propietario_id
  ON public.personajes_instancias (propietario_id);

CREATE INDEX IF NOT EXISTS idx_aventura_exploracion_ficha_id
  ON public.aventura_exploracion (ficha_id);

DO $rewrite$
DECLARE
  v_definition text;
  v_eco_old text;
  v_eco_new text;
  v_hab_old text;
  v_hab_new text;
  v_before jsonb;
  v_after jsonb;
  v_started timestamptz;
  v_baseline_ms numeric;
  v_candidate_ms numeric;
  v_bytes_before integer;
  v_bytes_after integer;
BEGIN
  v_definition := pg_get_functiondef(
    'public.get_mundo_inicial_ambiental_v3()'::regprocedure
  );

  v_eco_old := $eco_old$
  cross join (
    select distinct ecosistema_id
    from public.v_ecosistema_factores_abioticos_v1
  ) e
  join public.v_ecosistema_factores_abioticos_v1 v
    on v.ecosistema_id=e.ecosistema_id
$eco_old$;

  v_eco_new := $eco_new$
  cross join public.v_ecosistema_factores_abioticos_v1 v
$eco_new$;

  v_hab_old := $hab_old$
  cross join (
    select distinct habitat_id
    from public.v_habitat_factores_abioticos_v1
  ) h
  join public.v_habitat_factores_abioticos_v1 v
    on v.habitat_id=h.habitat_id
$hab_old$;

  v_hab_new := $hab_new$
  cross join public.v_habitat_factores_abioticos_v1 v
$hab_new$;

  IF (length(v_definition)-length(replace(v_definition,v_eco_old,''))) / length(v_eco_old) <> 1
     OR (length(v_definition)-length(replace(v_definition,v_hab_old,''))) / length(v_hab_old) <> 1 THEN
    RAISE EXCEPTION 'Los bloques del snapshot no aparecen exactamente una vez; no se modifica la función.';
  END IF;

  v_started := clock_timestamp();
  v_before := public.get_mundo_inicial_ambiental_v3();
  PERFORM public.get_mundo_inicial_ambiental_v3();
  v_baseline_ms := extract(epoch FROM clock_timestamp()-v_started)*1000;
  v_bytes_before := octet_length(v_before::text);

  v_definition := replace(v_definition,v_eco_old,v_eco_new);
  v_definition := replace(v_definition,v_hab_old,v_hab_new);
  v_definition := replace(v_definition,'    e.ecosistema_id,','    v.ecosistema_id,');
  v_definition := replace(v_definition,'    h.habitat_id,','    v.habitat_id,');
  v_definition := replace(v_definition,'group by s.id,e.ecosistema_id','group by s.id,v.ecosistema_id');
  v_definition := replace(v_definition,'group by s.id,h.habitat_id','group by s.id,v.habitat_id');

  EXECUTE v_definition;

  v_started := clock_timestamp();
  v_after := public.get_mundo_inicial_ambiental_v3();
  PERFORM public.get_mundo_inicial_ambiental_v3();
  v_candidate_ms := extract(epoch FROM clock_timestamp()-v_started)*1000;
  v_bytes_after := octet_length(v_after::text);

  IF v_before IS DISTINCT FROM v_after THEN
    RAISE EXCEPTION 'El JSON del snapshot cambió. Se revierte la optimización.';
  END IF;

  IF v_bytes_before <> v_bytes_after THEN
    RAISE EXCEPTION 'Cambió el tamaño del snapshot (% vs %).',v_bytes_before,v_bytes_after;
  END IF;

  IF v_candidate_ms > v_baseline_ms * 1.50 THEN
    RAISE EXCEPTION 'La consulta candidata fue demasiado lenta (% ms vs % ms); se revierte.',
      round(v_candidate_ms,2),round(v_baseline_ms,2);
  END IF;

  RAISE NOTICE 'World snapshot v3 equivalence=PASS bytes=% baseline_ms=% candidate_ms=%',
    v_bytes_after,round(v_baseline_ms,2),round(v_candidate_ms,2);
END
$rewrite$;

COMMIT;
