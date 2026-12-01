-- Keep the catalog view as a controlled, sanitized gateway.
-- It intentionally runs with its owner so non-admin users can receive only
-- published/visible rows and masked learning requirements without direct
-- SELECT access to the raw catalog table.
alter view public.dones_catalogo_visible reset (security_invoker);
revoke select on table public.dones_catalogo from authenticated;
grant select on table public.dones_catalogo_visible to authenticated;
revoke all privileges on table public.dones_catalogo_visible from anon;
