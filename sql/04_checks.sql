/* 04_checks.sql - data quality checks. Screenshot these for your README:
   showing that you checked your data is half of what makes this project
   look professional. */

SET search_path TO econvote;

\echo '--- Check 1: counties per election year (expect ~3,100 each year)'
SELECT year, COUNT(*) AS counties
FROM county_votes
GROUP BY year
ORDER BY year;

\echo '--- Check 2: national Democratic two-party share (compare to official results)'
SELECT year,
       ROUND(100.0 * SUM(dem_votes) / SUM(dem_votes + rep_votes), 2) AS dem_two_party_pct
FROM county_votes
GROUP BY year
ORDER BY year;

\echo '--- Check 3: election counties with no unemployment data, by state'
\echo '    (Connecticut is expected: BLS now reports CT by planning region, not county)'
SELECT v.state_po, COUNT(*) AS missing_county_years
FROM county_votes v
LEFT JOIN county_econ e ON e.fips = v.fips AND e.year = v.year
WHERE e.fips IS NULL
GROUP BY v.state_po
ORDER BY missing_county_years DESC;

\echo '--- Check 4: counties with unemployment but no income data, by state'
\echo '    (Virginia is expected: BEA combines some independent cities with counties)'
SELECT LEFT(fips, 2) AS state_fips, COUNT(*) AS missing_county_years
FROM county_econ
WHERE pc_income IS NULL
GROUP BY 1
ORDER BY missing_county_years DESC
LIMIT 10;

\echo '--- Check 5: impossible values (should return no rows)'
SELECT 'negative votes' AS problem, COUNT(*) FROM county_votes WHERE dem_votes < 0 OR rep_votes < 0
HAVING COUNT(*) > 0
UNION ALL
SELECT 'rate out of range', COUNT(*) FROM county_econ WHERE unemp_rate NOT BETWEEN 0 AND 50
HAVING COUNT(*) > 0;
