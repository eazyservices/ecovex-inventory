-- ============================================================
-- ECOVEX INVENTORY — migration v20
-- Run in Supabase SQL editor after Sql/migration_v19.sql.
--
-- Replaces the active formula for five products with the latest
-- SOPs, each normalised to a 1 L base so the Batch Calculator on
-- the Formulas page can scale it to any batch size:
--   Tyre Polish V4.2 Rev 2    (source batch 5,200 g, every quantity
--                              is the source figure / 5.2)
--   Interior Cleaner V2       (source batch 1,000 g)
--   Glass Cleaner Rev 5.2     (source batch 1,000 ml)
--   Microfiber Cleaner Rev 5.3 (source batch 1 kg)
--   Waterless Wash Batch 4    (source batch 2,000 g, so every
--                              quantity is the source figure / 2)
-- Older formulas for these products are archived, not deleted.
-- Each new formula goes under the existing product (solution), so
-- no new solutions are created and no extra reorder alerts appear.
--
-- Mapping notes (please check these against your actual stock):
-- - New chemical: SLES 70% Active. Both the Interior V2 and
--   Microfiber Rev 5.3 sheets specify SLES 70%, but your existing
--   chemical is SLES 28%. Mapping 70% onto 28% would understate
--   consumption by 2.5x, so it is kept separate.
-- - Amino Silicone Emulsion: the Waterless Batch 4 sheet says 60%,
--   Tyre Polish V4.2 says 45%. Both use the one generic chemical.
--   If those are really two different products, tell me and I
--   will split them.
-- - Tyre Polish V4.2: citric acid 50% solution allowance is up to
--   26 g per 5,200 g. Modelled at half (13 g solution = 6.5 g
--   citric, same approach as V4.1) with water recomputed so the
--   batch still totals exactly 5,200 g. Xanthan, dimethicone and
--   PEG-40 are removed in V4.2. HEC replaces xanthan.
-- - Polyquaternium-7: sheet gives no strength, mapped to your
--   existing Polyquaternium-7 (50% active).
-- - Interior V2 fragrance: sheet just says fragrance oil, mapped
--   to Citrus / Signature Fragrance (the interior-cleaner scent
--   already in stock). Glass and Waterless use the oil-based
--   Fragrance Oil (Lemon or Tea Tree).
-- - Glass colour: sheet gives no colour name, kept as Colour Rose
--   Pink Liquid, same as the previous Glass formula.
-- - pH-trim solutions (1% citric, 1% NaOH, 10% NaOH backup) and
--   optional or colour-drop items are not tracked as stock. They
--   have no fixed dose. They are noted on each formula instead.
-- - Where a sheet gives a range (top-up water, acid solution used)
--   the midpoint is modelled, same approach as earlier migrations.
-- ============================================================

-- ---------- 1. New chemical ----------

insert into chemicals (name, alt_name, unit, reorder_level) values
  ('SLES 70% Active', 'Sodium Laureth Sulfate 70%', 'g', 100)
on conflict (name) do nothing;

-- ---------- 1b. Remove duplicated ingredient rows on Tyre Polish V4.1 ----------
-- migration_v19 had no guard against being run twice, which stored every
-- ingredient of that formula twice (28 rows instead of 14). This removes
-- only exact duplicates (same formula, chemical and quantity) and keeps one.

delete from formula_ingredients a
using formula_ingredients b
where a.formula_id = b.formula_id
  and a.chemical_id = b.chemical_id
  and a.qty_per_batch = b.qty_per_batch
  and a.id > b.id
  and a.formula_id in (select id from formulas where manual_url = 'manuals/tyre-polish-v4-1.html');

-- ---------- 2. Archive the superseded formulas ----------

update formulas f
set is_active = false
from solutions s
where f.solution_id = s.id
  and s.name in ('All-in-1 Interior Cleaner (RTO)', 'Ecovex Glass Cleaner Concentrate V4.0', 'Microfiber Cleaner', 'Body Wash Solution', 'Tyre Polish')
  and f.is_active = true
  and coalesce(f.manual_url, '') not in (
    'manuals/tyre-polish-v4-2.html',
    'manuals/interior-cleaner-v2.html',
    'manuals/glass-cleaner-rev-5-2.html',
    'manuals/microfiber-cleaner-rev-5-3.html',
    'manuals/waterless-wash-batch-4.html'
  );

-- ---------- 3. New formula rows ----------

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Tyre Polish', 1, 'V4.2 Rev 2',
  'Thickened satin concentrate, dilute 1:3. Source sheet is a 5,200 g batch for one 5 L can, quantities here are per 1 kg. HEC replaces xanthan, dimethicone and PEG-40 are removed, amino silicone raised to keep active silicone at 29.65 percent. pH target 5.8-6.2 (ideal 6.0), corrected with citric acid. Sheet allows up to 26 g of 50 percent solution per batch, modelled at half (1.25 g citric per kg) with water reduced to match. Use within 2-3 months. Amino silicone is specified at 45 percent, do not use a 60 percent grade at this quantity.',
  'manuals/tyre-polish-v4-2.html', true
from solutions s
where s.name = 'Tyre Polish'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/tyre-polish-v4-2.html');

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Interior Cleaner', 1, 'V2',
  'Concentrate, 1 kg bench batch. Dilute 1:20 light, 1:10 standard, 1:5 heavy, 1:3 spot. Stronger and more alkaline than V1 (final pH 10.0), so run the SOP surface tests on scrap trim before customer use. pH trim uses a 20% citric solution (SOP expects 6-16 g, modelled at 11 g = 2.2 g citric). The 10% NaOH backup is not tracked. Polysorbate 20 is 20 g, or 30 g with water cut to 445 g if the teaspoon test stays cloudy. Fragrance is mapped to Citrus / Signature Fragrance.',
  'manuals/interior-cleaner-v2.html', true
from solutions s
where s.name = 'All-in-1 Interior Cleaner (RTO)'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/interior-cleaner-v2.html');

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Glass Cleaner Concentrate', 1, 'Rev 5.2',
  'Coco Glucoside version, use at 1:200 (5 ml in 1 L RO water), pH 6.0-6.5, PPF and tint safe. Flammable concentrate (about 44% IPA). RO water is 407 ml base + 9 ml colour premix + 27.5 ml top-up (SOP range 15-40 ml). Volumes add to more than 1,000 because IPA and water contract on mixing. The 1% citric and 1% NaOH pH-trim solutions are not tracked. Polysorbate 20 may need up to 10 ml total if the fragrance premix stays hazy.',
  'manuals/glass-cleaner-rev-5-2.html', true
from solutions s
where s.name = 'Ecovex Glass Cleaner Concentrate V4.0'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/glass-cleaner-rev-5-2.html');

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Microfiber Cleaner', 1, 'Rev 5.3',
  'HEC-thickened, pH 8.2-8.5, 4-week use-by with no preservative. Quantities are for the tested HEC at 0.90 percent. Other HEC grades change the HEC dose (0.6 to 3.2 percent), see the SOP grade table. Ingredients sum to 1,018 g per 1,000 g finished because about 18 g leaves as CO2 during neutralisation. Not tracked: optional Polysorbate 20 (3 g) and Tea Tree Oil (0.5 g), and BIT preservative (0.5 g) once you have it.',
  'manuals/microfiber-cleaner-rev-5-3.html', true
from solutions s
where s.name = 'Microfiber Cleaner'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/microfiber-cleaner-rev-5-3.html');

insert into formulas (solution_id, name, base_batch_litres, version, notes, manual_url, is_active)
select s.id, 'Waterless Wash', 1, 'Batch 4',
  'Hydrophobic waterless wash with CAPB 30% and amino silicone at 12 percent solids. Source sheet is a 2 kg batch, quantities here are per 1 kg. Use at 1:100 standard, 1:50 heavy, 1:25 very heavy (1:200 is retired). Citric acid is modelled as the full 6 g per kg that gets weighed out (about 4.5 g is typically used, the rest of the 60 g solution is discarded). Dye is added by the drop after a jar test and is not tracked. Silicone must be poured over a full 4 minutes and pH brought to 5.5 before it goes in.',
  'manuals/waterless-wash-batch-4.html', true
from solutions s
where s.name = 'Body Wash Solution'
  and not exists (select 1 from formulas x where x.manual_url = 'manuals/waterless-wash-batch-4.html');

-- ---------- 4. Ingredients (1 L / 1 kg base) ----------

-- Tyre Polish V4.2 Rev 2 (source 5,200 g divided by 5.2, sums to exactly 1000)
insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 385.2, 'Phase A water + dye-solution water + final top-up, recomputed for the modelled citric acid'),
  ('Silicone Emulsion (55% active)', 380.0, 'Stir the drum before weighing, it creams in its own container'),
  ('Amino Silicone Emulsion', 194.42, 'Sheet specifies 45 percent. Added first in Phase D'),
  ('Isopropyl Alcohol (IPA) (90%)', 15.0, 'Used to disperse the HEC (slurry premix P1)'),
  ('HEC', 5.96, 'High-viscosity grade you already tested. Thickness can be fine-tuned in step D8'),
  ('Phenoxyethanol (97-99%)', 7.98, null),
  ('Polysorbate 80 (Tween 80)', 5.0, 'Premixed with the fragrance oil (P3), 2.5 parts to 1 part oil'),
  ('Potassium Sorbate (food grade)', 2.02, null),
  ('Fragrance Oil (Lemon or Tea Tree)', 2.02, 'Oil-based, premix with Polysorbate 80, never add neat. Sheet names no scent'),
  ('Citric Acid (anhydrous)', 1.25, 'pH 5.8-6.2. Sheet allows up to 26 g of 50 percent solution per 5,200 g, modelled at half. Record actual use'),
  ('Disodium EDTA', 0.96, null),
  ('Colorant', 0.19, 'Water-soluble dye, run jar test J2 against the amino silicone first')
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/tyre-polish-v4-2.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- Interior Cleaner V2 (sums to exactly 1000)
insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 482.8, 'Step 6 charge 455 g + water in the acid solution + typical top-up to weight'),
  ('Isopropyl Alcohol (IPA) (90%)', 130.0, 'Flammable, window open and no flame'),
  ('C8/C10 APG', 175.0, 'Caprylyl/capryl glucoside 50%, added in 2-3 goes'),
  ('Coco Glucoside (APG)', 60.0, null),
  ('Propylene Glycol (99.5%)', 40.0, 'Part of the glycol premix with phenoxyethanol and ethylhexylglycerin'),
  ('Sodium Xylene Sulphonate Liquid 40%', 30.0, 'Must go in before the surfactants'),
  ('SLES 70% Active', 20.0, 'Sheet specifies SLES 70%'),
  ('Polysorbate 20 (Tween 20)', 20.0, 'Premixed with the fragrance oil. Use 30 g if the teaspoon test is cloudy'),
  ('Citrus / Signature Fragrance (automotive compatible)', 6.0, 'Premix with Polysorbate 20, never add neat. Sheet says only fragrance oil'),
  ('Disodium EDTA', 10.0, 'Sprinkle slowly, takes 8-12 minutes to dissolve'),
  ('Sodium Bicarbonate (baking soda)', 10.0, null),
  ('Phenoxyethanol (97-99%)', 8.0, null),
  ('Sodium Gluconate', 5.0, null),
  ('Citric Acid (anhydrous)', 2.2, 'pH trim to 10.0 using a 20% solution. SOP expects 6-16 g of solution, midpoint 11 g. Record actual use per batch'),
  ('Ethylhexylglycerin (99%)', 1.0, null)
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/interior-cleaner-v2.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- Glass Cleaner Rev 5.2 (volumes, so total exceeds 1000 by design)
insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('Isopropyl Alcohol (IPA) (90%)', 495.0, 'Add slowly down the wall in 3-4 portions'),
  ('RO / Distilled Water', 443.5, '407 ml base + 9 ml for the colour premix + 27.5 ml top-up (SOP range 15-40 ml)'),
  ('Coco Glucoside (APG)', 60.0, null),
  ('Polysorbate 20 (Tween 20)', 6.0, 'Fragrance premix solubiliser. Add 1 ml at a time up to 10 ml total if hazy'),
  ('Phenoxyethanol (97-99%)', 5.0, null),
  ('Disodium EDTA', 3.0, 'Sprinkle slowly, must be fully clear before continuing'),
  ('Citric Acid (anhydrous)', 3.0, 'Fixed 3 g charge. The 1% citric pH-trim solution is not tracked'),
  ('Fragrance Oil (Lemon or Tea Tree)', 2.0, 'Oil-based, premix with Polysorbate 20 and never add neat'),
  ('Colour Rose Pink Liquid', 1.0, 'Premix with 9 ml water and filter. Sheet gives no colour name')
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/glass-cleaner-rev-5-2.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- Microfiber Cleaner Rev 5.3 (sums to 1018, 18 g leaves as CO2)
insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 821.5, '700 g initial charge + about 121.5 g top-up to exact final weight'),
  ('SLES 70% Active', 90.0, 'Sheet specifies SLES 70% (6.3% active)'),
  ('Sodium Bicarbonate (baking soda)', 44.0, 'Add in 6-8 portions, about 10 litres of CO2 comes off per kg'),
  ('CAPB', 25.0, 'Sheet specifies 30%'),
  ('Citric Acid (anhydrous)', 26.0, 'Added before the HEC so it disperses without hydrating'),
  ('HEC', 9.0, 'Tested grade at 0.90%. Sprinkle through a sieve, never tip in'),
  ('Disodium EDTA', 2.5, null)
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/microfiber-cleaner-rev-5-3.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- Waterless Wash Batch 4 (source 2,000 g divided by 2, sums to exactly 1000)
insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 405.5, 'Initial charge + water for the acid and silicone mixes + top-up to exact weight'),
  ('Amino Silicone Emulsion', 200.0, 'Sheet specifies 60%. Dilute 1:1 with water first, pour over a full 4 minutes'),
  ('Coco Glucoside (APG)', 120.0, null),
  ('CAPB', 100.0, 'Sheet specifies 30%. If yours is a different strength see the sheet rule: grams = 60 / active fraction (per 2 kg)'),
  ('Polyquaternium-7 (50% active)', 70.0, 'Sheet gives no strength. Added before the silicone'),
  ('Propylene Glycol (99.5%)', 30.0, 'Part of the glycol mix'),
  ('Isopropyl Alcohol (IPA) (90%)', 30.0, 'Part of the glycol mix, window open and no flame'),
  ('Polysorbate 20 (Tween 20)', 20.0, 'All of it goes into the fragrance premix (8 parts to 1 part oil)'),
  ('Phenoxyethanol (97-99%)', 9.0, 'Part of the glycol mix'),
  ('Citric Acid (anhydrous)', 6.0, 'Weighed out as a 20% solution to bring pH to 5.5 before the silicone. Typically about 4.5 g is used'),
  ('Disodium EDTA', 3.0, null),
  ('Sodium Gluconate', 3.0, null),
  ('Fragrance Oil (Lemon or Tea Tree)', 2.5, 'Oil-based, premix into the Polysorbate 20 first'),
  ('Ethylhexylglycerin (99%)', 1.0, 'Part of the glycol mix, use the 0.01 g scale')
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.manual_url = 'manuals/waterless-wash-batch-4.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);

-- ---------- 5. Check the result ----------
-- Expect 5 active rows. Tyre Polish 12 ingredients, Interior 15,
-- Glass 9, Microfiber 7, Waterless 14. Totals of about 1000, 1000,
-- 1018.5, 1018 and 1000.

select f.name, f.version, f.is_active, count(fi.id) as ingredients, round(sum(fi.qty_per_batch)::numeric, 2) as total_per_batch
from formulas f
left join formula_ingredients fi on fi.formula_id = f.id
where f.manual_url in (
  'manuals/tyre-polish-v4-2.html',
  'manuals/interior-cleaner-v2.html',
  'manuals/glass-cleaner-rev-5-2.html',
  'manuals/microfiber-cleaner-rev-5-3.html',
  'manuals/waterless-wash-batch-4.html'
)
group by f.name, f.version, f.is_active
order by f.name;
