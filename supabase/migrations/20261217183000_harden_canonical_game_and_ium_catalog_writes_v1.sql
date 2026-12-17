BEGIN;

DROP POLICY IF EXISTS personajes_game_insert ON public.personajes_game;
DROP POLICY IF EXISTS personajes_game_update ON public.personajes_game;
DROP POLICY IF EXISTS personajes_game_delete ON public.personajes_game;

DROP POLICY IF EXISTS dialogos_game_insert ON public.dialogos_game;
DROP POLICY IF EXISTS dialogos_game_update ON public.dialogos_game;
DROP POLICY IF EXISTS dialogos_game_delete ON public.dialogos_game;

DROP POLICY IF EXISTS "Solo administradores pueden editar reinos" ON public.reinos;

DROP POLICY IF EXISTS lugares_insert ON public.ciudades;
DROP POLICY IF EXISTS lugares_update ON public.ciudades;
DROP POLICY IF EXISTS lugares_delete ON public.ciudades;

DROP POLICY IF EXISTS write_all ON public.lugares;
DROP POLICY IF EXISTS oris_all ON public.oris;

DROP POLICY IF EXISTS estructura_geometrias_all ON public.estructura_geometrias;
CREATE POLICY estructura_geometrias_select_public
  ON public.estructura_geometrias FOR SELECT TO PUBLIC USING (true);

DROP POLICY IF EXISTS fisica_conceptos_all ON public.fisica_conceptos;
CREATE POLICY fisica_conceptos_select_public
  ON public.fisica_conceptos FOR SELECT TO PUBLIC USING (true);

DROP POLICY IF EXISTS write_all ON public.item_lugares;
DROP POLICY IF EXISTS write_all ON public.planta_lugares;
DROP POLICY IF EXISTS "Escritura autenticada de planta_lugares" ON public.planta_ciudades;

ALTER POLICY admin_universal_all_access ON public.categorias_ium_v1
  USING (is_admin()) WITH CHECK (is_admin());

ALTER POLICY admin_universal_all_access ON public.iums_categorias
  USING (is_admin()) WITH CHECK (is_admin());

CREATE POLICY oris_select_public
  ON public.oris FOR SELECT TO PUBLIC USING (true);

REVOKE ALL PRIVILEGES ON TABLE
  public.personajes_game,
  public.dialogos_game,
  public.reinos,
  public.lugares,
  public.ciudades,
  public.oris,
  public.categorias_ium_v1,
  public.iums_categorias,
  public.estructura_geometrias,
  public.fisica_conceptos,
  public.item_lugares,
  public.planta_lugares,
  public.planta_ciudades
FROM anon;

GRANT SELECT ON TABLE
  public.reinos,
  public.lugares,
  public.ciudades,
  public.oris,
  public.categorias_ium_v1,
  public.iums_categorias,
  public.estructura_geometrias,
  public.fisica_conceptos,
  public.item_lugares,
  public.planta_lugares,
  public.planta_ciudades
TO anon;

REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE
  public.personajes_game,
  public.dialogos_game,
  public.reinos,
  public.lugares,
  public.ciudades,
  public.oris,
  public.categorias_ium_v1,
  public.iums_categorias,
  public.estructura_geometrias,
  public.fisica_conceptos,
  public.item_lugares,
  public.planta_lugares,
  public.planta_ciudades
FROM authenticated;

COMMIT;
