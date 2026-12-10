create table if not exists public.riesgo_criaturas_especies (
  id uuid primary key default gen_random_uuid(),
  criatura_id uuid not null unique references public.criaturas(id) on delete cascade,
  nivel text null check (nivel is null or nivel in ('C-I','C-II','C-III','C-IV','C-V')),
  estado_clasificacion text not null default 'no_determinado'
    check (estado_clasificacion in ('no_determinado','clasificado','en_revision')),
  confianza text null check (confianza is null or confianza in ('confirmada','probable','limitada')),
  etiquetas text[] not null default '{}',
  resumen_publico text not null default '',
  clasificacion_provisional boolean not null default false,
  ratificada_consejo boolean not null default false,
  autoridad_emisora text not null default 'Oficina de Evaluación de Amenazas',
  ultima_revision_at timestamptz null,
  proxima_revision_at timestamptz null,
  publicado boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint riesgo_criaturas_especies_nivel_estado_check
    check ((estado_clasificacion = 'clasificado' and nivel is not null)
       or (estado_clasificacion <> 'clasificado' and nivel is null)),
  constraint riesgo_criaturas_especies_c_v_check
    check (nivel <> 'C-V' or clasificacion_provisional or ratificada_consejo)
);
comment on table public.riesgo_criaturas_especies is
  'IPC: clasificación universal de riesgo por especie. Los registros sin evidencia suficiente permanecen como Riesgo no determinado.';
comment on column public.riesgo_criaturas_especies.nivel is
  'Grado IPC C-I a C-V. NULL cuando el riesgo no está determinado o la clasificación está en revisión.';
comment on column public.riesgo_criaturas_especies.etiquetas is
  'Naturalezas documentadas: FIS, BIO, MEN, TER, SOC, ETE, DES.';

create table if not exists public.riesgo_criaturas_individuos (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique,
  criatura_id uuid not null references public.criaturas(id) on delete restrict,
  nombre_registro text not null default '',
  nivel text null check (nivel is null or nivel in ('C-I','C-II','C-III','C-IV','C-V')),
  estado_clasificacion text not null default 'no_determinado'
    check (estado_clasificacion in ('no_determinado','clasificado','en_revision')),
  confianza text null check (confianza is null or confianza in ('confirmada','probable','limitada')),
  etiquetas text[] not null default '{}',
  resumen_publico text not null default '',
  publicado boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint riesgo_criaturas_individuos_nivel_estado_check
    check ((estado_clasificacion = 'clasificado' and nivel is not null)
       or (estado_clasificacion <> 'clasificado' and nivel is null))
);
comment on table public.riesgo_criaturas_individuos is
  'IPC: evaluaciones excepcionales de ejemplares individuales. No modifican la clasificación universal de su especie.';

create table if not exists public.riesgo_organizaciones_criminales (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique,
  nombre_registro text not null,
  alias text[] not null default '{}',
  nivel text null check (nivel is null or nivel in ('G-I','G-II','G-III','G-IV','G-V')),
  estado_clasificacion text not null default 'no_determinado'
    check (estado_clasificacion in ('no_determinado','clasificado','en_revision')),
  estado_organizacion text not null default 'desconocida'
    check (estado_organizacion in ('activa','inactiva','desarticulada','fragmentada','desconocida')),
  confianza text null check (confianza is null or confianza in ('confirmada','probable','limitada')),
  zona_actividad text not null default '',
  integrantes_estimados integer null check (integrantes_estimados is null or integrantes_estimados >= 0),
  etiquetas text[] not null default '{}',
  descripcion_interna text not null default '',
  clasificacion_provisional boolean not null default false,
  ratificada_consejo boolean not null default false,
  autoridad_emisora text not null default 'Oficina de Evaluación de Amenazas',
  ultima_revision_at timestamptz null,
  proxima_revision_at timestamptz null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint riesgo_organizaciones_nivel_estado_check
    check ((estado_clasificacion = 'clasificado' and nivel is not null)
       or (estado_clasificacion <> 'clasificado' and nivel is null)),
  constraint riesgo_organizaciones_g_v_check
    check (nivel <> 'G-V' or clasificacion_provisional or ratificada_consejo)
);
comment on table public.riesgo_organizaciones_criminales is
  'RAP: clasificación reservada de organizaciones criminales. El grado corresponde a la organización, no automáticamente a sus integrantes.';

create table if not exists public.riesgo_alertas_publicas (
  id uuid primary key default gen_random_uuid(),
  codigo text not null unique,
  titulo text not null,
  descripcion text not null,
  zona text not null default '',
  estado text not null default 'activa' check (estado in ('activa','resuelta')),
  publicado boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
comment on table public.riesgo_alertas_publicas is
  'Avisos de seguridad publicados por la Guardia. No exponen expedientes criminales ni identidades reservadas.';

create table if not exists public.riesgo_clasificaciones_historial (
  id uuid primary key default gen_random_uuid(),
  entidad_tipo text not null check (entidad_tipo in ('especie','individuo','organizacion')),
  entidad_id uuid not null,
  nivel_anterior text null,
  nivel_nuevo text null,
  estado_anterior text null,
  estado_nuevo text not null,
  tipo_revision text not null check (tipo_revision in ('inicial','periodica','extraordinaria')),
  autoridad text not null,
  provisional boolean not null default false,
  ratificada_consejo boolean not null default false,
  justificacion text not null,
  evidencias text not null default '',
  created_at timestamptz not null default now()
);
comment on table public.riesgo_clasificaciones_historial is
  'Historial institucional de clasificaciones, revisiones ordinarias y extraordinarias.';

alter table public.riesgo_criaturas_especies enable row level security;
alter table public.riesgo_criaturas_individuos enable row level security;
alter table public.riesgo_organizaciones_criminales enable row level security;
alter table public.riesgo_alertas_publicas enable row level security;
alter table public.riesgo_clasificaciones_historial enable row level security;

drop policy if exists riesgo_especies_lectura_publica on public.riesgo_criaturas_especies;
create policy riesgo_especies_lectura_publica on public.riesgo_criaturas_especies
  for select to anon, authenticated using (publicado = true);
drop policy if exists riesgo_especies_admin_insert on public.riesgo_criaturas_especies;
create policy riesgo_especies_admin_insert on public.riesgo_criaturas_especies
  for insert to authenticated with check ((select public.is_admin()));
drop policy if exists riesgo_especies_admin_update on public.riesgo_criaturas_especies;
create policy riesgo_especies_admin_update on public.riesgo_criaturas_especies
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists riesgo_especies_admin_delete on public.riesgo_criaturas_especies;
create policy riesgo_especies_admin_delete on public.riesgo_criaturas_especies
  for delete to authenticated using ((select public.is_admin()));

drop policy if exists riesgo_individuos_lectura_publica on public.riesgo_criaturas_individuos;
create policy riesgo_individuos_lectura_publica on public.riesgo_criaturas_individuos
  for select to anon, authenticated using (publicado = true);
drop policy if exists riesgo_individuos_admin_insert on public.riesgo_criaturas_individuos;
create policy riesgo_individuos_admin_insert on public.riesgo_criaturas_individuos
  for insert to authenticated with check ((select public.is_admin()));
drop policy if exists riesgo_individuos_admin_update on public.riesgo_criaturas_individuos;
create policy riesgo_individuos_admin_update on public.riesgo_criaturas_individuos
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists riesgo_individuos_admin_delete on public.riesgo_criaturas_individuos;
create policy riesgo_individuos_admin_delete on public.riesgo_criaturas_individuos
  for delete to authenticated using ((select public.is_admin()));

drop policy if exists riesgo_organizaciones_admin_all on public.riesgo_organizaciones_criminales;
create policy riesgo_organizaciones_admin_all on public.riesgo_organizaciones_criminales
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists riesgo_alertas_lectura_publica on public.riesgo_alertas_publicas;
create policy riesgo_alertas_lectura_publica on public.riesgo_alertas_publicas
  for select to anon, authenticated using (publicado = true);
drop policy if exists riesgo_alertas_admin_write on public.riesgo_alertas_publicas;
create policy riesgo_alertas_admin_write on public.riesgo_alertas_publicas
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists riesgo_historial_admin_all on public.riesgo_clasificaciones_historial;
create policy riesgo_historial_admin_all on public.riesgo_clasificaciones_historial
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

revoke all on public.riesgo_criaturas_especies from anon, authenticated;
grant select on public.riesgo_criaturas_especies to anon, authenticated;
grant insert, update, delete on public.riesgo_criaturas_especies to authenticated;
revoke all on public.riesgo_criaturas_individuos from anon, authenticated;
grant select on public.riesgo_criaturas_individuos to anon, authenticated;
grant insert, update, delete on public.riesgo_criaturas_individuos to authenticated;
revoke all on public.riesgo_organizaciones_criminales from anon, authenticated;
grant select, insert, update, delete on public.riesgo_organizaciones_criminales to authenticated;
revoke all on public.riesgo_alertas_publicas from anon, authenticated;
grant select on public.riesgo_alertas_publicas to anon, authenticated;
grant insert, update, delete on public.riesgo_alertas_publicas to authenticated;
revoke all on public.riesgo_clasificaciones_historial from anon, authenticated;
grant select, insert, update, delete on public.riesgo_clasificaciones_historial to authenticated;

insert into public.riesgo_criaturas_especies (criatura_id, estado_clasificacion, resumen_publico)
select c.id, 'no_determinado', 'La especie figura en el catálogo de Torres. Su clasificación está pendiente de una evaluación respaldada por evidencias.'
from public.criaturas c
on conflict (criatura_id) do nothing;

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
  r.proxima_revision_at
from public.criaturas c
join public.riesgo_criaturas_especies r on r.criatura_id = c.id
where r.publicado = true
order by c.nombre;

grant select on public.v_ipc_catalogo_publico to anon, authenticated;
