-- ============================================================
-- ECOVEX INVENTORY — migration v17
-- Run in Supabase SQL editor after Sql/migration_v16.sql.
--
-- Adds two things to Chemicals:
-- 1. A proper stock adjustment mechanism — corrects available_qty
--    to a known-right number via a logged, auditable delta, rather
--    than editing a computed figure directly (available_qty is
--    derived from purchases minus usage, it isn't a stored column).
-- 2. Archive/delete for chemicals no longer in use — same pattern
--    already used for Formulas (is_active flag + an Archived
--    section in Manage Chemicals), so retired chemicals stop
--    cluttering the "add ingredient" / "log purchase" dropdowns
--    without losing their purchase/usage history.
-- ============================================================

-- ---------- 1. Archive flag ----------

alter table chemicals add column if not exists is_active boolean not null default true;

-- ---------- 2. Stock adjustments ----------
-- One row per correction. qty_delta can be positive (found more
-- than the books show) or negative (found less). Kept separate from
-- chemical_purchases so it never distorts the purchased-quantity
-- audit trail or (now that avg_unit_cost comes from the directly
-- editable chemicals.current_unit_cost, per migration_v8) costing.

create table if not exists chemical_stock_adjustments (
  id uuid primary key default gen_random_uuid(),
  chemical_id uuid not null references chemicals(id),
  adjustment_date date not null default current_date,
  qty_delta numeric not null,
  reason text,
  created_at timestamptz not null default now()
);

alter table chemical_stock_adjustments enable row level security;
drop policy if exists "Public read/write - chemical_stock_adjustments" on chemical_stock_adjustments;
create policy "Public read/write - chemical_stock_adjustments" on chemical_stock_adjustments for all using (true) with check (true);

-- ---------- 3. chemical_stock view: add is_active, total_adjusted, and fold the adjustment into available_qty ----------
-- CREATE OR REPLACE VIEW can only append new columns at the end, not
-- insert one in the middle of the existing list — and dropping the
-- view outright fails because formula_max_producible (migration_v12)
-- is built on top of it. So every pre-existing column stays in its
-- original name/position, and the two new ones (is_active,
-- total_adjusted) are appended at the end instead.

create or replace view chemical_stock as
select
  c.id,
  c.name,
  c.alt_name,
  c.unit,
  coalesce((select sum(cp.quantity) from chemical_purchases cp where cp.chemical_id = c.id), 0) as total_purchased,
  coalesce((select sum(cu.qty_used) from chemical_usage_log cu where cu.chemical_id = c.id), 0) as total_used,
  coalesce((select sum(cp.quantity) from chemical_purchases cp where cp.chemical_id = c.id), 0)
    - coalesce((select sum(cu.qty_used) from chemical_usage_log cu where cu.chemical_id = c.id), 0)
    + coalesce((select sum(a.qty_delta) from chemical_stock_adjustments a where a.chemical_id = c.id), 0) as available_qty,
  c.current_unit_cost as avg_unit_cost,
  c.reorder_level,
  case when
    (coalesce((select sum(cp.quantity) from chemical_purchases cp where cp.chemical_id = c.id), 0)
    - coalesce((select sum(cu.qty_used) from chemical_usage_log cu where cu.chemical_id = c.id), 0)
    + coalesce((select sum(a.qty_delta) from chemical_stock_adjustments a where a.chemical_id = c.id), 0))
    <= c.reorder_level
  then 'Reorder' else 'OK' end as status,
  c.is_active,
  coalesce((select sum(a.qty_delta) from chemical_stock_adjustments a where a.chemical_id = c.id), 0) as total_adjusted
from chemicals c
order by c.name;
