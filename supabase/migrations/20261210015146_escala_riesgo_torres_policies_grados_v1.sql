drop policy if exists riesgo_escalas_admin_write on public.riesgo_escalas_grados;
drop policy if exists riesgo_escalas_admin_insert on public.riesgo_escalas_grados;
create policy riesgo_escalas_admin_insert on public.riesgo_escalas_grados
  for insert to authenticated with check ((select public.is_admin()));
drop policy if exists riesgo_escalas_admin_update on public.riesgo_escalas_grados;
create policy riesgo_escalas_admin_update on public.riesgo_escalas_grados
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists riesgo_escalas_admin_delete on public.riesgo_escalas_grados;
create policy riesgo_escalas_admin_delete on public.riesgo_escalas_grados
  for delete to authenticated using ((select public.is_admin()));

drop policy if exists riesgo_naturalezas_admin_write on public.riesgo_naturalezas;
drop policy if exists riesgo_naturalezas_admin_insert on public.riesgo_naturalezas;
create policy riesgo_naturalezas_admin_insert on public.riesgo_naturalezas
  for insert to authenticated with check ((select public.is_admin()));
drop policy if exists riesgo_naturalezas_admin_update on public.riesgo_naturalezas;
create policy riesgo_naturalezas_admin_update on public.riesgo_naturalezas
  for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
drop policy if exists riesgo_naturalezas_admin_delete on public.riesgo_naturalezas;
create policy riesgo_naturalezas_admin_delete on public.riesgo_naturalezas
  for delete to authenticated using ((select public.is_admin()));
