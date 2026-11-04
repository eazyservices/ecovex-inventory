-- ============================================================
-- ECOVEX INVENTORY — migration v21
-- Run in Supabase SQL editor after Sql/migration_v20.sql.
--
-- Interior Cleaner V2 and Microfiber Rev 5.3 specify SLES 70%, but
-- the SLES you actually stock is SLES 28%. This converts both formulas
-- to the 28% product so they use real stock and give the same active.
--
-- Conversion: 28% needs 70 / 28 = 2.5 times the quantity of 70% for the
-- same active surfactant. The extra material is mostly water, so the
-- difference (1.5 times the old SLES quantity) comes out of the RO water
-- to keep the batch weight unchanged.
--   Interior Cleaner V2:  SLES 20 g -> 50 g,  water 482.8 -> 452.8
--   Microfiber Rev 5.3:   SLES 90 g -> 225 g, water 821.5 -> 686.5
--
-- The SOP pages still read 70% as originally written. When you weigh
-- a batch, use the quantities from the Batch Calculator on the
-- Formulas page. The unused 'SLES 70% Active' chemical is hidden
-- if it has no stock history.
-- ============================================================

-- ---------- 1. Take the extra water out of the RO water row ----------

update formula_ingredients w
set qty_per_batch = w.qty_per_batch - (s.qty_per_batch * 1.5),
    notes = coalesce(w.notes, '') || ' (reduced to make room for SLES 28% in place of 70%)'
from formula_ingredients s
join chemicals cs on cs.id = s.chemical_id and cs.name = 'SLES 70% Active'
join chemicals cw on cw.name = 'RO / Distilled Water'
where w.formula_id = s.formula_id
  and w.chemical_id = cw.id;

-- ---------- 2. Switch the SLES row to the 28% chemical ----------

update formula_ingredients s
set chemical_id = (select id from chemicals where name = 'SLES 28% Active'),
    qty_per_batch = s.qty_per_batch * 2.5,
    notes = 'Sheet specifies SLES 70%. Converted to the SLES 28% you stock at 2.5 times the quantity, same active. Extra water taken out of the RO water.'
where s.chemical_id = (select id from chemicals where name = 'SLES 70% Active');

-- ---------- 3. Note it on the two formulas ----------

update formulas
set notes = coalesce(notes, '') || ' SLES: the sheet says 70%, quantities here are converted to the SLES 28% you stock (2.5 times), with the extra water taken out of the RO water.'
where manual_url in ('manuals/interior-cleaner-v2.html', 'manuals/microfiber-cleaner-rev-5-3.html')
  and coalesce(notes, '') not like '%converted to the SLES 28%%';

-- ---------- 4. Hide the unused 70% chemical ----------

update chemicals c
set is_active = false
where c.name = 'SLES 70% Active'
  and not exists (select 1 from formula_ingredients x where x.chemical_id = c.id)
  and not exists (select 1 from chemical_purchases x where x.chemical_id = c.id)
  and not exists (select 1 from chemical_usage_log x where x.chemical_id = c.id)
  and not exists (select 1 from chemical_stock_adjustments x where x.chemical_id = c.id);

-- ---------- 5. Check the result ----------
-- Expect Interior: SLES 28% 50 and water 452.8, total 1000.
-- Expect Microfiber: SLES 28% 225 and water 686.5, total 1018.

select f.name, f.version,
  max(case when c.name = 'SLES 28% Active' then fi.qty_per_batch end) as sles_28,
  max(case when c.name = 'RO / Distilled Water' then fi.qty_per_batch end) as water,
  round(sum(fi.qty_per_batch)::numeric, 2) as total_per_batch
from formulas f
join formula_ingredients fi on fi.formula_id = f.id
join chemicals c on c.id = fi.chemical_id
where f.manual_url in ('manuals/interior-cleaner-v2.html', 'manuals/microfiber-cleaner-rev-5-3.html')
group by f.name, f.version
order by f.name;
