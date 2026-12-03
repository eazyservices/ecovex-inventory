-- ============================================================
-- ECOVEX INVENTORY — migration v25
-- Run in Supabase SQL editor after Sql/migration_v24.sql.
-- Make sure the editor is on the project ending rppdpyvxobaozpgnybwz.
-- Test first by running a count on formula_ingredients.
--
-- Adds the Waterless Wash 1 L v3 sheet (2 Dec) as the active car wash
-- formula. This is the sheet used for the 2 Dec batch. It replaces
-- Waterless Wash Batch 4, which is archived (not deleted).
--
-- It goes under the existing Car Wash product (called Body Wash Solution)
-- so no new product or extra reorder alert is created.
--
-- The sheet is a 1,000 g batch, so the formula is built on a 1 L base with
-- the exact sheet figures. Logging 1 L deducts what the sheet lists.
--
-- Mapping notes:
-- - IPA: the sheet is written for IPA 99% (27.50 g). You stock IPA 90%, so
--   it uses the sheet's own rule: 30.00 g of 90% with 2.50 g taken out of the
--   Step 1 water.
-- - Citric acid: weighed as 6.00 g to make a 20 percent solution, about 25 g
--   of the 30 g is used. Modelled as the full 6.00 g that gets weighed, same
--   as Batch 4.
-- - Water: 101.50 (Step 1 at 90 percent IPA) + 120.00 (silicone mix)
--   + 24.00 (acid solution) + about 20.00 (top-up), less the unused part of
--   the acid solution, set so the total is exactly 1,000.
-- - Polyquaternium-7: sheet gives no strength, mapped to your existing
--   Polyquaternium-7 (50% active).
-- - Amino silicone is the 60 percent grade you stock, no conversion needed.
-- - Optional dye (cationic or nonionic only) is not tracked.
-- ============================================================

-- ---------- 1. Archive the superseded car wash formula ----------

update formulas f
set is_active = false
from solutions s
where f.solution_id = s.id
  and s.name = 'Body Wash Solution'
  and f.is_active = true
  and coalesce(f.manual_url, '') <> 'manuals/waterless-wash-1l-v3.html';

-- ---------- 2. New formula ----------

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Waterless Wash', 1, '1 L v3',
  'Hydrophobic waterless wash, 1,000 g batch from the 2 Dec sheet. Surfactant 13.70 percent, amino silicone solids 14.70 percent, Polyquaternium-7 solids 0.63 percent, target pH 5.5. Use at 1:100 standard (10 mL per litre), 1:50 heavy, 1:25 very heavy. Quantities are the exact sheet figures. IPA is converted from the sheet 99 percent to your 90 percent (30 g, with 2.5 g less water). Citric is modelled as the full 6 g weighed for the 20 percent solution, about 25 g of the 30 g made is used. pH must be 5.5 before the silicone goes in, and the silicone mix is poured over a full 3 minutes. Optional dye is not tracked and must be cationic or nonionic.',
  'manuals/waterless-wash-1l-v3.html', true
from solutions s
where s.name = 'Body Wash Solution'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/waterless-wash-1l-v3.html');

-- ---------- 3. Ingredients (exact sheet figures, 1,000 g batch) ----------

insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 260.5, 'Step 1 charge 101.5 g warm + 120 g for the silicone mix + water in the acid solution + top-up to exactly 1,000 g'),
  ('Amino Silicone Emulsion', 245.0, 'Your 60 percent grade. Mixed with 120 g water first, poured over a full 3 minutes at Step 15'),
  ('Coco Glucoside (APG)', 150.0, 'Sheet specifies 50 percent, wall-pour in 2-3 goes'),
  ('CAPB', 140.0, 'Sheet specifies 30 percent'),
  ('Polyquaternium-7 (50% active)', 70.0, 'Sheet gives no strength. Added after the pH is at 5.5 and before the silicone'),
  ('Propylene Glycol (99.5%)', 60.0, 'Part of the glycol mix'),
  ('Isopropyl Alcohol (IPA) (90%)', 30.0, 'Sheet says 27.5 g of 99 percent, converted to 90 percent per the sheet rule. Window open and no flame'),
  ('Polysorbate 20 (Tween 20)', 20.0, 'Goes into the glass jar first, then the fragrance oil on top'),
  ('Phenoxyethanol (97-99%)', 9.0, 'Part of the glycol mix'),
  ('Citric Acid (anhydrous)', 6.0, 'Weighed for a 30 g 20 percent solution, about 25 g of it is used for pH 5.5. Record actual use per batch'),
  ('Disodium EDTA', 3.0, 'Sprinkle into warm water, clear in 4-6 minutes'),
  ('Sodium Gluconate', 3.0, 'Only after the EDTA has fully dissolved'),
  ('Fragrance Oil (Lemon or Tea Tree)', 2.5, 'Oil-based, premix into the Polysorbate 20 first, never add neat'),
  ('Ethylhexylglycerin (99%)', 1.0, 'Part of the glycol mix, use the 0.01 g scale')
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/waterless-wash-1l-v3.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- ---------- 4. Check the result ----------
-- Expect: the 1 L v3 row active with 14 ingredients, total 1000.00,
-- and Batch 4 shown as not active.

select f.name, f.version, f.is_active, count(fi.id) as ingredients,
  round(sum(fi.qty_per_batch)::numeric, 2) as total_per_batch
from formulas f
join solutions s on s.id = f.solution_id
left join formula_ingredients fi on fi.formula_id = f.id
where s.name = 'Body Wash Solution'
  and f.manual_url in ('manuals/waterless-wash-1l-v3.html', 'manuals/waterless-wash-batch-4.html')
group by f.name, f.version, f.is_active
order by f.is_active desc;
