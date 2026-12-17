BEGIN;

DROP POLICY IF EXISTS "Permitir actualización por endpoint" ON public.suscriptores;
DROP POLICY IF EXISTS "Permitir lectura al service role" ON public.suscriptores;
DROP POLICY IF EXISTS "Permitir inserción pública" ON public.suscriptores;
DROP POLICY IF EXISTS "Permitir suscripcion publica" ON public.suscriptores;

CREATE POLICY suscriptores_public_insert
ON public.suscriptores
FOR INSERT
TO anon
WITH CHECK (true);

REVOKE ALL PRIVILEGES ON TABLE public.suscriptores FROM anon;
GRANT INSERT ON TABLE public.suscriptores TO anon;
GRANT USAGE, SELECT ON SEQUENCE public.suscriptores_id_seq TO anon;

REVOKE TRUNCATE, REFERENCES, TRIGGER ON TABLE public.suscriptores FROM authenticated;

COMMIT;
