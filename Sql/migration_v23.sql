-- ============================================================
-- ECOVEX INVENTORY — migration v23
-- Run in Supabase SQL editor after Sql/migration_v22.sql.
--
-- Interior Cleaner V2 is a concentrate, not a ready-to-use product.
-- The product it sits under was still called
-- "All-in-1 Interior Cleaner (RTO)", so the Formulas page showed an
-- RTO card. This renames that product to a concentrate so the RTO
-- card is replaced by the V2 concentrate card.
--
-- Renamed instead of adding a second product because the old one has
-- no batch logs, returns or kit items. It only has one old employee
-- issuance, which keeps pointing at the same product. A second product
-- would have left an unused RTO entry in the Solutions stock list.
-- ============================================================

update solutions
set name = 'All-in-1 Interior Cleaner (Concentrate)'
where name = 'All-in-1 Interior Cleaner (RTO)';

-- Check the result. Expect two rows under the new name, the active V2
-- formula first and then the archived IC-600 V1.0.

select s.name as product, f.name as formula, f.version, f.is_active
from formulas f
join solutions s on s.id = f.solution_id
where s.name = 'All-in-1 Interior Cleaner (Concentrate)'
order by f.is_active desc, f.version;
