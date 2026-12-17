BEGIN;

DROP POLICY IF EXISTS "Todo permitido para Franilover" ON public.ingredientes;
DROP POLICY IF EXISTS "Usuarios pueden ver solo sus propios ingredientes" ON public.ingredientes;

CREATE POLICY ingredientes_select_own
ON public.ingredientes
FOR SELECT
TO authenticated
USING (user_id = (SELECT auth.uid()));

CREATE POLICY ingredientes_insert_own
ON public.ingredientes
FOR INSERT
TO authenticated
WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY ingredientes_update_own
ON public.ingredientes
FOR UPDATE
TO authenticated
USING (user_id = (SELECT auth.uid()))
WITH CHECK (user_id = (SELECT auth.uid()));

CREATE POLICY ingredientes_delete_own
ON public.ingredientes
FOR DELETE
TO authenticated
USING (user_id = (SELECT auth.uid()));

REVOKE ALL PRIVILEGES ON TABLE public.ingredientes FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.ingredientes TO authenticated;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE public.ingredientes FROM authenticated;

COMMIT;
