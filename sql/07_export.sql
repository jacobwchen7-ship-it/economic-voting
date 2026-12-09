/* 07_export.sql - write every result table to results/ as CSV,
   ready for Excel, Tableau Public or Python charts. */

SET search_path TO econvote;

\copy (SELECT * FROM q1_by_year ORDER BY year)                       TO 'results/q1_by_year.csv'         WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM q2_within_state ORDER BY year)                  TO 'results/q2_within_state.csv'    WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM q3_quintiles ORDER BY year, pain_quintile)      TO 'results/q3_quintiles.csv'       WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM q4_unemp_vs_income ORDER BY year)               TO 'results/q4_unemp_vs_income.csv' WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM q5_by_era ORDER BY era)                         TO 'results/q5_by_era.csv'          WITH (FORMAT csv, HEADER true)
\copy (SELECT * FROM q6_surprises ORDER BY year, surprise_rank)      TO 'results/q6_surprises.csv'       WITH (FORMAT csv, HEADER true)
-- County-level file for a map (FIPS codes join to any US county map)
\copy (SELECT year, fips, state_po, county_name, ROUND(d_unemp::NUMERIC, 2) AS d_unemp, ROUND(100 * inc_swing::NUMERIC, 2) AS inc_swing_pts FROM analysis ORDER BY year, fips) TO 'results/county_level.csv' WITH (FORMAT csv, HEADER true)

\echo 'Results written to results/'
