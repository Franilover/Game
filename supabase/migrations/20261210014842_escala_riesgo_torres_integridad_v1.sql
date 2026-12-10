alter table public.riesgo_criaturas_especies
  drop constraint if exists riesgo_criaturas_especies_nivel_estado_check;
alter table public.riesgo_criaturas_especies
  add constraint riesgo_criaturas_especies_nivel_estado_check
  check (
    (estado_clasificacion = 'clasificado' and nivel is not null)
    or (estado_clasificacion = 'no_determinado' and nivel is null)
    or estado_clasificacion = 'en_revision'
  );

alter table public.riesgo_criaturas_individuos
  drop constraint if exists riesgo_criaturas_individuos_nivel_estado_check;
alter table public.riesgo_criaturas_individuos
  add constraint riesgo_criaturas_individuos_nivel_estado_check
  check (
    (estado_clasificacion = 'clasificado' and nivel is not null)
    or (estado_clasificacion = 'no_determinado' and nivel is null)
    or estado_clasificacion = 'en_revision'
  );
alter table public.riesgo_criaturas_individuos
  add column if not exists clasificacion_provisional boolean not null default false,
  add column if not exists ratificada_consejo boolean not null default false,
  add column if not exists autoridad_emisora text not null default 'Oficina de Evaluación de Amenazas',
  add column if not exists ultima_revision_at timestamptz null,
  add column if not exists proxima_revision_at timestamptz null;
alter table public.riesgo_criaturas_individuos
  add constraint riesgo_criaturas_individuos_c_v_check
  check (nivel <> 'C-V' or clasificacion_provisional or ratificada_consejo);

alter table public.riesgo_organizaciones_criminales
  drop constraint if exists riesgo_organizaciones_nivel_estado_check;
alter table public.riesgo_organizaciones_criminales
  add constraint riesgo_organizaciones_nivel_estado_check
  check (
    (estado_clasificacion = 'clasificado' and nivel is not null)
    or (estado_clasificacion = 'no_determinado' and nivel is null)
    or estado_clasificacion = 'en_revision'
  );

drop policy if exists riesgo_historial_admin_all on public.riesgo_clasificaciones_historial;
drop policy if exists riesgo_historial_admin_read on public.riesgo_clasificaciones_historial;
create policy riesgo_historial_admin_read on public.riesgo_clasificaciones_historial
  for select to authenticated using ((select public.is_admin()));
drop policy if exists riesgo_historial_admin_insert on public.riesgo_clasificaciones_historial;
create policy riesgo_historial_admin_insert on public.riesgo_clasificaciones_historial
  for insert to authenticated with check ((select public.is_admin()));
revoke update, delete on public.riesgo_clasificaciones_historial from authenticated;
grant select, insert on public.riesgo_clasificaciones_historial to authenticated;
