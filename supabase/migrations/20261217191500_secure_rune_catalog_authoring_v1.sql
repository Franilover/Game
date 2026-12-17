BEGIN;

DROP POLICY IF EXISTS "Authenticated users can manage runas" ON public.runas;

CREATE POLICY runas_select_authenticated
ON public.runas
FOR SELECT
TO authenticated
USING (true);

REVOKE ALL PRIVILEGES ON TABLE public.runas FROM anon;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
  ON TABLE public.runas FROM authenticated;
GRANT SELECT ON TABLE public.runas TO authenticated;

COMMIT;
