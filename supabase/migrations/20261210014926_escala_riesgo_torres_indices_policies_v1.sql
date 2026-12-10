create index if not exists idx_riesgo_criaturas_individuos_criatura_id
  on public.riesgo_criaturas_individuos (criatura_id);

drop policy if exists riesgo_especies_lectura_publica on public.riesgo_criaturas_especies;
drop policy if exists riesgo_especies_select_public on public.riesgo_criaturas_especies;
create policy riesgo_especies_select_public on public.riesgo_criaturas_especies
  for select to anon, authenticated
  using (publicado = true or (select public.is_admin()));

drop policy if exists riesgo_individuos_lectura_publica on public.riesgo_criaturas_individuos;
drop policy if exists riesgo_individuos_select_public on public.riesgo_criaturas_individuos;
create policy riesgo_individuos_select_public on public.riesgo_criaturas_individuos
  for select to anon, authenticated
  using (publicado = true or (select public.is_admin()));

drop policy if exists riesgo_alertas_lectura_publica on public.riesgo_alertas_publicas;
drop policy if exists riesgo_alertas_select_public on public.riesgo_alertas_publicas;
create policy riesgo_alertas_select_public on public.riesgo_alertas_publicas
  for select to anon, authenticated
  using (publicado = true or (select public.is_admin()));

drop policy if exists riesgo_alertas_admin_write on public.riesgo_alertas_publicas;
drop policy if exists riesgo_alertas_admin_insert on public.riesgo_alertas_publicas;
create policy riesgo_alertas_admin_insert on public.riesgo_alertas_publicas
  for insert to authenticated with check ((select public.is_admin()));
drop policy if exists riesgo_alertas_admin_update on public.riesgo_alertas_publicas;
create policy riesgo_alertas_admin_update on public.riesgo_alertas_publicas
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists riesgo_alertas_admin_delete on public.riesgo_alertas_publicas;
create policy riesgo_alertas_admin_delete on public.riesgo_alertas_publicas
  for delete to authenticated using ((select public.is_admin()));
