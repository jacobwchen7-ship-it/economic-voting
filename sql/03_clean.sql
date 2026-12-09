/* 03_clean.sql - build the cleaned county-year tables */

SET search_path TO econvote;

-- County two-party votes.
-- MIT reports some counties as one TOTAL row per candidate and others split
-- by vote method (election day, absentee, early...) - sometimes both. Rule,
-- per reporting unit (county code + name) and candidate: use the TOTAL row if one exists, otherwise add
-- up the method rows. Never both, or votes get double counted.
CREATE TABLE county_votes AS
WITH has_total AS (
    SELECT DISTINCT year, county_fips, county_name, candidate
    FROM raw_president
    WHERE mode = 'TOTAL'
),
deduped AS (
    SELECT r.*
    FROM raw_president r
    LEFT JOIN has_total h
           ON h.year = r.year
          AND h.county_fips = r.county_fips
          AND h.county_name IS NOT DISTINCT FROM r.county_name   -- Kansas City shares Jackson's code but reports on its own
          AND h.candidate = r.candidate
    WHERE h.county_fips IS NULL OR r.mode = 'TOTAL'
),
units AS (
    -- Map every reporting unit to its county. Kansas City, MO reports apart
    -- from Jackson County, under a code that changes between years (2938000,
    -- later 36000), so it is matched by name and folded into Jackson (29095).
    SELECT d.*,
           CASE WHEN d.state_po = 'MO' AND d.county_name = 'KANSAS CITY' THEN '29095'
                ELSE COALESCE(x.new_fips, d.county_fips)
           END AS fips
    FROM deduped d
    LEFT JOIN fips_crosswalk x ON x.old_fips = d.county_fips
    WHERE d.county_fips IS NOT NULL
      AND d.state_po <> 'AK'      -- Alaska reports by legislative district, not county
)
SELECT
    year,
    fips,
    state_po,
    MIN(county_name)                                         AS county_name,
    SUM(candidatevotes) FILTER (WHERE party = 'DEMOCRAT')    AS dem_votes,
    SUM(candidatevotes) FILTER (WHERE party = 'REPUBLICAN')  AS rep_votes
FROM units
GROUP BY year, fips, state_po;

ALTER TABLE county_votes ADD PRIMARY KEY (year, fips);


-- County economy by year. Unemployment rate is recomputed from counts so
-- merged counties (crosswalk) get a correctly weighted rate.
CREATE TABLE county_econ AS
WITH laus AS (
    SELECT COALESCE(x.new_fips, l.fips) AS fips, l.year,
           SUM(l.labor_force)           AS labor_force,
           SUM(l.unemployed)            AS unemployed
    FROM raw_laus l
    LEFT JOIN fips_crosswalk x ON x.old_fips = l.fips
    GROUP BY 1, 2
),
income AS (
    SELECT COALESCE(x.new_fips, i.fips) AS fips, i.year,
           MAX(i.pc_income)             AS pc_income
    FROM raw_income i
    LEFT JOIN fips_crosswalk x ON x.old_fips = i.fips
    GROUP BY 1, 2
)
SELECT
    l.fips,
    l.year,
    ROUND(100.0 * l.unemployed / NULLIF(l.labor_force, 0), 2) AS unemp_rate,
    l.labor_force,
    inc.pc_income
FROM laus l
LEFT JOIN income inc ON inc.fips = l.fips AND inc.year = l.year;

ALTER TABLE county_econ ADD PRIMARY KEY (fips, year);

