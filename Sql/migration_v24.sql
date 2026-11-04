-- ============================================================
-- ECOVEX INVENTORY — migration v24
-- Run in Supabase SQL editor after Sql/migration_v23.sql.
-- Make sure the editor is on the project ending rppdpyvxobaozpgnybwz.
--
-- Makes the Tyre Polish V4.2 Rev 3 formula match its SOP exactly.
-- Until now the formula was stored per 1 kg (sheet divided by 5.2), so
-- logging a 5 L batch deducted 5,000 g worth of chemicals, about 4 percent
-- less than the 5,200 g the sheet tells you to weigh.
--
-- The sheet treats one 5,200 g batch as one 5 L can (fill weight about
-- 4,950-5,000 g plus a retained sample and losses). So the formula is now
-- built on a 5 L base using the sheet's exact figures. Logging 5 L deducts
-- exactly what the SOP lists, and the Batch Calculator at 5 L shows the
-- same numbers as the SOP.
--
-- Water is the balance to 5,200 g. The sheet's 2,236.5 g assumes the full
-- 26 g citric acid allowance is used. The formula models citric at half
-- (6.5 g anhydrous) so water is 2,256.0 g, which covers the unused half.
-- ============================================================

-- ---------- 1. Ingredient quantities (exact sheet figures for 5,200 g) ----------

update formula_ingredients fi
set qty_per_batch = v.qty
from formulas f, chemicals c,
  (values
    ('RO / Distilled Water', 2256.0),
    ('Silicone Emulsion (55% active)', 1976.0),
    ('Amino Silicone Emulsion', 758.0),
    ('Isopropyl Alcohol (IPA) (90%)', 78.0),
    ('HEC', 31.0),
    ('Phenoxyethanol (97-99%)', 41.5),
    ('Polysorbate 80 (Tween 80)', 26.0),
    ('Potassium Sorbate (food grade)', 10.5),
    ('Fragrance Oil (Lemon or Tea Tree)', 10.5),
    ('Citric Acid (anhydrous)', 6.5),
    ('Disodium EDTA', 5.0),
    ('Colorant', 1.0)
  ) as v(cname, qty)
where fi.formula_id = f.id
  and fi.chemical_id = c.id
  and c.name = v.cname
  and f.manual_url = 'manuals/tyre-polish-v4-2.html';

-- ---------- 2. Base batch and notes ----------

update formulas
set base_batch_litres = 5,
    notes = 'Thickened satin concentrate, dilute 1:3. Quantities are the exact 5,200 g batch from the sheet, which fills one 5 L can, so log 5 L for a full batch. HEC replaces xanthan, dimethicone and PEG-40 are removed. Rev 3 uses the 60 percent amino silicone you stock (758 g) with the difference in water, active silicone 29.65 percent. pH target 5.8-6.2 (ideal 6.0), corrected with citric acid. Sheet allows up to 26 g of 50 percent solution, modelled at half (6.5 g citric) with water 2,256 g to cover the unused half. Use within 2-3 months.'
where manual_url = 'manuals/tyre-polish-v4-2.html';

-- ---------- 3. Check the result ----------
-- Expect base 5, 12 ingredients, silicone 1976, amino 758, HEC 31,
-- water 2256, total 5200.

select f.name, f.version, f.base_batch_litres, count(fi.id) as ingredients,
  max(case when c.name = 'Silicone Emulsion (55% active)' then fi.qty_per_batch end) as silicone_55,
  max(case when c.name = 'Amino Silicone Emulsion' then fi.qty_per_batch end) as amino,
  max(case when c.name = 'HEC' then fi.qty_per_batch end) as hec,
  max(case when c.name = 'RO / Distilled Water' then fi.qty_per_batch end) as water,
  round(sum(fi.qty_per_batch)::numeric, 2) as total_per_batch
from formulas f
join formula_ingredients fi on fi.formula_id = f.id
join chemicals c on c.id = fi.chemical_id
where f.manual_url = 'manuals/tyre-polish-v4-2.html'
group by f.name, f.version, f.base_batch_litres;
