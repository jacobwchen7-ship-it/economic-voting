/* 02_load.sql - load the clean CSVs.
   \copy is a psql command that reads files from YOUR computer, so run psql
   from the project root folder (paths below are relative to it). */

SET search_path TO econvote;

\copy raw_president (year, state_po, county_name, county_fips, candidate, party, candidatevotes, mode) FROM 'data/clean/elections.csv' WITH (FORMAT csv, HEADER true)
\copy raw_laus (fips, year, labor_force, employed, unemployed, unemp_rate) FROM 'data/clean/unemployment.csv' WITH (FORMAT csv, HEADER true)
\copy raw_income (fips, year, pc_income) FROM 'data/clean/income.csv' WITH (FORMAT csv, HEADER true)

SELECT 'raw_president' AS table_name, COUNT(*) AS rows FROM raw_president
UNION ALL SELECT 'raw_laus',   COUNT(*) FROM raw_laus
UNION ALL SELECT 'raw_income', COUNT(*) FROM raw_income;
