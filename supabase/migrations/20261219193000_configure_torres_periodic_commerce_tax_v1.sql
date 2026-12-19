create table if not exists public.game_economy_rules_v1 (
  rule_key text primary key,
  rule_value jsonb not null,
  description text not null default '',
  updated_at timestamptz not null default now(),
  constraint game_economy_rules_v1_key_nonempty check (length(trim(rule_key)) > 0)
);

alter table public.game_economy_rules_v1 enable row level security;

drop policy if exists "Game economy rules are readable by clients" on public.game_economy_rules_v1;
create policy "Game economy rules are readable by clients"
  on public.game_economy_rules_v1
  for select
  to anon, authenticated
  using (true);

revoke all on public.game_economy_rules_v1 from anon, authenticated;
grant select on public.game_economy_rules_v1 to anon, authenticated;
grant all on public.game_economy_rules_v1 to service_role;

insert into public.game_economy_rules_v1 (rule_key, rule_value, description)
values (
  'torres_commerce_tax',
  jsonb_build_object(
    'enabled', true,
    'rate_basis_points', 1000,
    'rate_percent', 10,
    'settlement_period_game_days', 5,
    'settlement_day_of_week', 4,
    'taxable_events', jsonb_build_array('final_retail_sale'),
    'excluded_events', jsonb_build_array('business_to_business_transfer', 'stock_restock', 'business_purchase_from_player'),
    'treasury_account', 'reino:torres'
  ),
  'Impuesto periódico de Torres: 10% de ventas finales minoristas, liquidado cada cinco días de juego. Excluye mayoristas, reposiciones y compras de mercancía al jugador.'
)
on conflict (rule_key) do update
set rule_value = excluded.rule_value,
    description = excluded.description,
    updated_at = now();
