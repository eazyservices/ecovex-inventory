-- ============================================================
-- ECOVEX INVENTORY — migration v22
-- Run in Supabase SQL editor after Sql/migration_v21.sql.
--
-- Updates the active Tyre Polish formula from V4.2 Rev 2 to V4.2 Rev 3.
-- Rev 3 corrects the amino silicone to the 60% grade you stock:
--   758 g instead of 1,011 g of a 45% grade, same 455 g of active.
-- The 253 g removed goes into water so the batch still totals 5,200 g.
--
-- Per 1 kg base (source 5,200 g divided by 5.2):
--   Amino Silicone Emulsion  194.42 -> 145.77
--   RO / Distilled Water     385.20 -> 433.85
-- Every other ingredient is unchanged. The citric acid allowance is still
-- modelled at half (1.25 g per kg) with water recomputed to match.
-- The formula total stays exactly 1000.
-- ============================================================

-- ---------- 1. Ingredient quantities ----------

update formula_ingredients fi
set qty_per_batch = 145.77,
    notes = 'Rev 3: your 60 percent grade, 758 g per 5,200 g batch (455 g active). Added first in Phase D'
from formulas f, chemicals c
where fi.formula_id = f.id
  and fi.chemical_id = c.id
  and f.manual_url = 'manuals/tyre-polish-v4-2.html'
  and c.name = 'Amino Silicone Emulsion';

update formula_ingredients fi
set qty_per_batch = 433.85,
    notes = 'Phase A water + dye-solution water + final top-up, recomputed for Rev 3 and the modelled citric acid'
from formulas f, chemicals c
where fi.formula_id = f.id
  and fi.chemical_id = c.id
  and f.manual_url = 'manuals/tyre-polish-v4-2.html'
  and c.name = 'RO / Distilled Water';

-- ---------- 2. Formula version and notes ----------

update formulas
set version = 'V4.2 Rev 3',
    notes = 'Thickened satin concentrate, dilute 1:3. Source sheet is a 5,200 g batch for one 5 L can, quantities here are per 1 kg. HEC replaces xanthan, dimethicone and PEG-40 are removed. Rev 3 uses the 60 percent amino silicone you stock (758 g per batch) with the difference in water, active silicone unchanged at 29.65 percent. pH target 5.8-6.2 (ideal 6.0), corrected with citric acid. Sheet allows up to 26 g of 50 percent solution per batch, modelled at half (1.25 g citric per kg) with water reduced to match. Use within 2-3 months.'
where manual_url = 'manuals/tyre-polish-v4-2.html';

-- ---------- 3. Check the result ----------
-- Expect version V4.2 Rev 3, 12 ingredients, amino 145.77, water 433.85,
-- total 1000.

select f.name, f.version, count(fi.id) as ingredients,
  max(case when c.name = 'Amino Silicone Emulsion' then fi.qty_per_batch end) as amino,
  max(case when c.name = 'RO / Distilled Water' then fi.qty_per_batch end) as water,
  round(sum(fi.qty_per_batch)::numeric, 2) as total_per_batch
from formulas f
join formula_ingredients fi on fi.formula_id = f.id
join chemicals c on c.id = fi.chemical_id
where f.manual_url = 'manuals/tyre-polish-v4-2.html'
group by f.name, f.version;
