-- Mara está registrada como refugiada y sin empleo ni ingreso automático.
-- Se expresa ese estado de forma explícita sin asignarle una fuente de dinero.
UPDATE public.personaje_game_perfiles_economicos e
SET modalidad_ingreso = 'sin_ingreso',
    salario_diario = 0,
    pagador_tipo = NULL,
    pagador_clave = NULL,
    updated_at = now()
FROM public.personajes_game pg
JOIN public.personajes p ON p.id = pg.personaje_id
WHERE e.personaje_game_id = pg.id
  AND lower(p.nombre) = 'mara'
  AND e.activo = true
  AND e.situacion_laboral = 'refugiado'
  AND e.modalidad_ingreso = 'por_definir'
  AND e.salario_diario = 0
  AND e.pagador_tipo IS NULL
  AND e.pagador_clave IS NULL;
