-- Keep the public-facing catalog view read-only for authenticated clients.
revoke insert, update, delete, truncate, references, trigger
on table public.dones_catalogo_visible
from authenticated;
grant select on table public.dones_catalogo_visible to authenticated;
