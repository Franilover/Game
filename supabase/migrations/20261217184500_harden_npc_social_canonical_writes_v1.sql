BEGIN;

DROP POLICY IF EXISTS personaje_social_authenticated ON public.personaje_social_v1;
DROP POLICY IF EXISTS personaje_regalos_authenticated ON public.personaje_regalos_v1;

REVOKE ALL PRIVILEGES ON TABLE
  public.personaje_social_v1,
  public.personaje_regalos_v1
FROM anon;

GRANT SELECT ON TABLE
  public.personaje_social_v1,
  public.personaje_regalos_v1
TO anon;

REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE
  public.personaje_social_v1,
  public.personaje_regalos_v1
FROM authenticated;

COMMIT;
