create or replace view public.v_ipc_catalogo_publico
with (security_invoker = true)
as
select
  c.id as criatura_id,
  c.nombre,
  coalesce(c.descripcion, '') as descripcion,
  coalesce(c.habitat, '') as habitat,
  r.nivel,
  r.estado_clasificacion,
  r.confianza,
  r.etiquetas,
  r.resumen_publico,
  r.ultima_revision_at,
  r.proxima_revision_at,
  g.denominacion as nivel_denominacion,
  g.criterio as nivel_criterio,
  g.respuesta_institucional as nivel_respuesta
from public.criaturas c
join public.riesgo_criaturas_especies r on r.criatura_id = c.id
left join public.riesgo_escalas_grados g on g.escala = 'IPC' and g.nivel = r.nivel
where r.publicado = true
order by c.nombre;
grant select on public.v_ipc_catalogo_publico to anon, authenticated;
