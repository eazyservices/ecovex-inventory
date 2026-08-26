-- ============================================================
-- ECOVEX INVENTORY — migration v18
-- Run in Supabase SQL editor after Sql/migration_v17.sql.
--
-- Wires up the IC-600 All-in-1 Interior Cleaner formula (created
-- through the app UI, currently with no ingredients and no SOP
-- link) from its master formula document — links the SOP and adds
-- its 11 ingredients per the validated 1kg pilot batch table.
--
-- Ingredient mapping notes:
-- - Most ingredients reuse existing chemicals exactly (RO Water,
--   Coco Glucoside, IPA 90%, PEG-40 HCO, Phenoxyethanol, EDTA).
-- - "Vegetable Glycerine 99%" maps to the existing 'Vegetable
--   Glycerin' chemical (added for Microfiber Cleaner), not the
--   plain 'Glycerin (99.5%)'.
-- - CAPB: this formula specs 35% active, your stocked CAPB is
--   tracked around 30%. Reused rather than split - it's a
--   small-dose (1% w/w) secondary co-surfactant, not a primary
--   active — but flagged on the ingredient row for visibility.
-- - Three new chemicals: Sodium PCA, Aloe Vera Extract, and the
--   Citrus/Signature Fragrance (distinct from the existing Lemon/
--   Tea Tree fragrance oil).
-- - Citric Acid 10% solution and NaOH 10% solution (both pH
--   adjusters, both q.s. with no defined dose in the source
--   document) are NOT tracked as stock-deducting ingredients —
--   same reasoning as retiring 'Citric Acid 50% solution' earlier:
--   prepared in-house as needed, not purchased pre-made, and there's
--   no fixed quantity to assign. Noted on the formula instead.
-- ============================================================

-- ---------- 1. New chemicals ----------

insert into chemicals (name, alt_name, unit, reorder_level) values
  ('Sodium PCA (51% active)', null, 'g', 5),
  ('Aloe Vera Extract (10:1, water soluble)', null, 'ml', 2.5),
  ('Citrus / Signature Fragrance (automotive compatible)', null, 'ml', 7.5)
on conflict (name) do nothing;

-- ---------- 2. Link the SOP and add a pH-adjustment note ----------

update formulas
set manual_url = 'manuals/interior-cleaner.html',
    notes = 'pH adjusted to 6.3-6.7 with 10% citric acid solution (down) or 10% NaOH solution (up), both q.s. — prepared in-house as needed, not tracked as chemical stock (no fixed dose given in the source SOP). See linked SOP for the full phase-by-phase procedure and QC targets.'
where name = 'IC-600 All-in-1 Interior Cleaner';

-- ---------- 3. Ingredients — 1L/1kg base batch (sums to exactly 1000g) ----------

insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join (values
  ('RO / Distilled Water', 884.0, 'Combines 834 g initial charge + 50 g final q.s. from the source SOP'),
  ('Coco Glucoside (APG)', 45.0, null),
  ('CAPB', 10.0, 'Formula spec calls for 35% active — your stocked CAPB is tracked around 30% (per its alt_name). Reused since this is a small-dose (1% w/w) secondary co-surfactant, not a primary active — flagging for awareness.'),
  ('Isopropyl Alcohol (IPA) (90%)', 20.0, null),
  ('Vegetable Glycerin', 5.0, null),
  ('Sodium PCA (51% active)', 5.0, null),
  ('Aloe Vera Extract (10:1, water soluble)', 2.5, null),
  ('PEG-40 Hydrogenated Castor Oil', 15.0, 'Premixed with the fragrance (Phase F) before adding to the main batch'),
  ('Citrus / Signature Fragrance (automotive compatible)', 7.5, 'Premixed with PEG-40 HCO above before adding — see Phase F/G'),
  ('Phenoxyethanol (97-99%)', 5.0, null),
  ('Disodium EDTA', 1.0, null)
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where f.name = 'IC-600 All-in-1 Interior Cleaner'
on conflict do nothing;
