-- ============================================================
-- ECOVEX INVENTORY — migration v19
-- Run in Supabase SQL editor after Sql/migration_v18.sql.
--
-- Wires up the Tyre Polish V4.1 revision (5 kg batch sheet). This
-- supersedes the currently-active "Tyre Polish — V3 (Rev 3.0)"
-- formula: drops Lecithin entirely, switches ratios, and removes
-- the separate wetting agent/defoamer. Targets the empty formula
-- shell already created through the app UI (no ingredients, no SOP
-- link yet) rather than assuming its exact name.
--
-- Ingredient mapping notes:
-- - All 14 ingredients reuse chemicals that already exist — none
--   created here. Silicone Emulsion (55% active) is the same item
--   introduced for Tyre Polish V3's IPA/silicone concentration fix.
-- - Citric acid 50% solution: the source sheet's own water figure
--   (196.5 g top-up, summing to exactly 5,000 g) only balances when
--   the full 25 g allowance is used — Phase G explicitly replaces
--   any unused citric acid with extra water. For a fixed stock-
--   planning number, this uses half that allowance (12.5 g of 50%
--   solution = 6.25 g anhydrous) and recomputes the water figure
--   from scratch so the batch still totals exactly 5,000 g. Same
--   anhydrous-equivalent treatment as the earlier Citric Acid 50%
--   solution retirement — tracked as 'Citric Acid (anhydrous)'.
-- - Amino Silicone Emulsion: sheet specifies 45% active; stocked
--   chemical has no % in its name (reused generically, same as V3).
-- - Fragrance oil: sheet just says "oil-based", no scent named;
--   reused against the existing 'Fragrance Oil (Lemon or Tea Tree)'
--   chemical, same assumption made for the Waterless Car Wash fix.
-- ============================================================

-- ---------- 1. Archive the superseded V3 formula ----------

update formulas
set is_active = false
where name = 'Tyre Polish — V3 (Rev 3.0)';

-- ---------- 2. Link the SOP, set batch basis and pH note ----------
-- Targets the empty shell: active, linked to the Tyre Polish
-- solution, and with no SOP link yet (V3 already has one, so this
-- reliably isolates the new row regardless of what it was named).

update formulas f
set manual_url = 'manuals/tyre-polish-v4-1.html',
    base_batch_litres = 1,
    notes = 'V4.1 revision — drops Lecithin, raises Silicone Emulsion 55% to 38% w/w, removes separate wetting agent/defoamer. pH target 6.0-6.5, corrected with Citric Acid (anhydrous) — source sheet allows up to 5 g/L (50% solution) as needed; modeled here at half that (~1.25 g/L) as a working average, with water reduced to match so the batch still totals 1000 g/L. See linked SOP for full phase-by-phase procedure and QC targets.'
from solutions s
where f.solution_id = s.id
  and s.name = 'Tyre Polish'
  and f.is_active = true
  and f.manual_url is null;

-- ---------- 3. Ingredients — 1L/1kg base batch (sums to exactly 1000g) ----------

insert into formula_ingredients (formula_id, chemical_id, qty_per_batch, notes)
select f.id, c.id, v.qty, v.note
from formulas f
join solutions s on f.solution_id = s.id
join (values
  ('RO / Distilled Water', 403.05, 'Combines Phase A water, the dye-solution water and the final top-up from the source SOP'),
  ('Silicone Emulsion (55% active)', 380.0, null),
  ('Amino Silicone Emulsion', 150.0, 'Source sheet specifies 45% active'),
  ('Dimethicone 100–350 cSt', 20.0, null),
  ('PEG-40 Hydrogenated Castor Oil', 10.0, 'Premixed with dimethicone (Phase C) before adding to the main batch'),
  ('Polysorbate 80 (Tween 80)', 5.0, 'Premixed with the fragrance oil (Phase F premix), not used as a standalone emulsifier in this revision'),
  ('Isopropyl Alcohol (IPA) (90%)', 15.0, 'Used to disperse xanthan gum (Phase B premix)'),
  ('Xanthan Gum (food/industrial grade)', 2.5, null),
  ('Disodium EDTA', 1.0, null),
  ('Phenoxyethanol (97-99%)', 8.0, null),
  ('Potassium Sorbate (food grade)', 2.0, null),
  ('Colorant', 0.2, null),
  ('Fragrance Oil (Lemon or Tea Tree)', 2.0, 'Source sheet specifies "oil-based fragrance" without naming a scent — reused against the fragrance oil already tracked for other formulas'),
  ('Citric Acid (anhydrous)', 1.25, 'Source sheet allows up to 5 g/L of 50% solution (2.5 g/L anhydrous) as needed for pH, only if it comes out above 6.5 — modeled at half that as a working average; see formula notes')
) as v(cname, qty, note) on true
join chemicals c on c.name = v.cname
where s.name = 'Tyre Polish'
  and f.is_active = true
  and f.manual_url = 'manuals/tyre-polish-v4-1.html'
  and not exists (select 1 from formula_ingredients x where x.formula_id = f.id);
