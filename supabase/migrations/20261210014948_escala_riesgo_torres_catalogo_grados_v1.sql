create table if not exists public.riesgo_escalas_grados (
  escala text not null check (escala in ('IPC','RAP')),
  nivel text not null,
  denominacion text not null,
  criterio text not null,
  respuesta_institucional text not null,
  orden smallint not null check (orden between 1 and 5),
  primary key (escala, nivel),
  unique (escala, orden),
  constraint riesgo_escalas_grados_nivel_check check (
    (escala = 'IPC' and nivel in ('C-I','C-II','C-III','C-IV','C-V'))
    or (escala = 'RAP' and nivel in ('G-I','G-II','G-III','G-IV','G-V'))
  )
);
comment on table public.riesgo_escalas_grados is
  'Definiciones canónicas de los cinco grados IPC y RAP de la Escala de Riesgo de Torres.';

create table if not exists public.riesgo_naturalezas (
  codigo text primary key check (codigo in ('FIS','BIO','MEN','TER','SOC','ETE','DES')),
  nombre text not null,
  descripcion text not null
);
comment on table public.riesgo_naturalezas is
  'Etiquetas complementarias de la naturaleza documentada de una amenaza. No sustituyen el grado de riesgo.';

alter table public.riesgo_escalas_grados enable row level security;
alter table public.riesgo_naturalezas enable row level security;

drop policy if exists riesgo_escalas_lectura_publica on public.riesgo_escalas_grados;
create policy riesgo_escalas_lectura_publica on public.riesgo_escalas_grados
  for select to anon, authenticated using (true);
drop policy if exists riesgo_escalas_admin_write on public.riesgo_escalas_grados;
create policy riesgo_escalas_admin_write on public.riesgo_escalas_grados
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

drop policy if exists riesgo_naturalezas_lectura_publica on public.riesgo_naturalezas;
create policy riesgo_naturalezas_lectura_publica on public.riesgo_naturalezas
  for select to anon, authenticated using (true);
drop policy if exists riesgo_naturalezas_admin_write on public.riesgo_naturalezas;
create policy riesgo_naturalezas_admin_write on public.riesgo_naturalezas
  for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

revoke all on public.riesgo_escalas_grados from anon, authenticated;
grant select on public.riesgo_escalas_grados to anon, authenticated;
grant insert, update, delete on public.riesgo_escalas_grados to authenticated;
revoke all on public.riesgo_naturalezas from anon, authenticated;
grant select on public.riesgo_naturalezas to anon, authenticated;
grant insert, update, delete on public.riesgo_naturalezas to authenticated;

insert into public.riesgo_escalas_grados
  (escala,nivel,denominacion,criterio,respuesta_institucional,orden)
values
  ('IPC','C-I','Observación','Riesgo bajo y localizado. Puede causar incidentes menores y suele manejarse con precauciones ordinarias.','Registro y vigilancia ordinaria.',1),
  ('IPC','C-II','Precaución','Puede herir o poner en peligro a una persona. Requiere medidas específicas para acercarse o atravesar su hábitat.','Precauciones y seguimiento local.',2),
  ('IPC','C-III','Peligrosa','Puede causar varias víctimas o comprometer una expedición.','Intervención de personal preparado.',3),
  ('IPC','C-IV','Crítica','Puede amenazar un asentamiento, una ruta importante o una comunidad.','Respuesta coordinada de la Guardia.',4),
  ('IPC','C-V','Extrema','Puede provocar daños de gran escala, expansión difícil de contener o una amenaza persistente para una región.','Protocolo extraordinario y ratificación del Consejo.',5),
  ('RAP','G-I','Individual','Amenaza limitada y sin capacidad demostrada de afectar a otras personas de forma sostenida.','Registro y vigilancia ordinaria.',1),
  ('RAP','G-II','Local','Puede poner en peligro a personas de una zona concreta o sostener actividades delictivas locales.','Seguimiento e investigación local.',2),
  ('RAP','G-III','Organizado','Dispone de colaboradores, recursos o métodos que amplían su capacidad de actuación.','Investigación formal y coordinación de unidades.',3),
  ('RAP','G-IV','Mayor','Puede comprometer varias zonas, infiltrarse en instituciones o coordinar actividades de gran alcance.','Coordinación de varias unidades.',4),
  ('RAP','G-V','Prioritario','Representa una amenaza excepcional para la seguridad del reino o su continuidad institucional.','Protocolo extraordinario y ratificación del Consejo.',5)
on conflict (escala,nivel) do update set
  denominacion = excluded.denominacion,
  criterio = excluded.criterio,
  respuesta_institucional = excluded.respuesta_institucional,
  orden = excluded.orden;

insert into public.riesgo_naturalezas (codigo,nombre,descripcion)
values
  ('FIS','Física','Fuerza, ataques y daño corporal.'),
  ('BIO','Biológica','Toxinas, infecciones y efectos orgánicos.'),
  ('MEN','Mental o conductual','Alteraciones documentadas de percepción, conducta o voluntad.'),
  ('TER','Territorial','Control, defensa o alteración de un territorio.'),
  ('SOC','Social u organizativa','Redes, influencia y coordinación.'),
  ('ETE','Eterium','Fenómenos y capacidades vinculadas al Eterium.'),
  ('DES','Desconocida','Naturaleza todavía sin identificar.')
on conflict (codigo) do update set
  nombre = excluded.nombre,
  descripcion = excluded.descripcion;
