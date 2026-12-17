BEGIN;

DROP POLICY IF EXISTS "Usuarios gestionan sus propios eventos" ON public.eventos;
DROP POLICY IF EXISTS "Usuarios ven sus propios eventos" ON public.eventos;

CREATE POLICY eventos_select_own
ON public.eventos
FOR SELECT
TO authenticated
USING (username = ((SELECT auth.jwt()) ->> 'username'));

CREATE POLICY eventos_insert_own
ON public.eventos
FOR INSERT
TO authenticated
WITH CHECK (username = ((SELECT auth.jwt()) ->> 'username'));

CREATE POLICY eventos_update_own
ON public.eventos
FOR UPDATE
TO authenticated
USING (username = ((SELECT auth.jwt()) ->> 'username'))
WITH CHECK (username = ((SELECT auth.jwt()) ->> 'username'));

CREATE POLICY eventos_delete_own
ON public.eventos
FOR DELETE
TO authenticated
USING (username = ((SELECT auth.jwt()) ->> 'username'));

REVOKE ALL PRIVILEGES ON TABLE public.eventos FROM anon;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE public.eventos FROM authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.eventos TO authenticated;

COMMIT;
