/* 06_questions.sql - the research questions.
   Each one is also saved as a view (q1_..., q2_...) so 07_export.sql can
   write the results to CSV for charts. */

SET search_path TO econvote;

-- Q1. In each election, did counties whose unemployment rose more than the
--     national average swing against the incumbent party? (expect a negative slope)
CREATE VIEW q1_by_year AS
SELECT
    year,
    COUNT(*)                                                                  AS counties,
    ROUND(CORR(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 3)            AS corr_unemp,
    ROUND(100 * REGR_SLOPE(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 2) AS swing_pts_per_1pt_unemp,
    ROUND(REGR_R2(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 3)         AS r_squared
FROM analysis
GROUP BY year;

-- Q2. Same question, comparing counties only with others in the same state
CREATE VIEW q2_within_state AS
SELECT
    year,
    ROUND(CORR(inc_swing_rel_state, d_unemp_rel_state)::NUMERIC, 3)            AS corr_within_state,
    ROUND(100 * REGR_SLOPE(inc_swing_rel_state, d_unemp_rel_state)::NUMERIC, 2) AS swing_pts_per_1pt_unemp
FROM analysis
GROUP BY year;

-- Q3. Chart-ready: counties split into five equal groups by economic pain.
--     Vote-weighted so large counties count for more.
CREATE VIEW q3_quintiles AS
WITH bucketed AS (
    SELECT *,
           NTILE(5) OVER (PARTITION BY year ORDER BY d_unemp_rel_natl) AS pain_quintile
    FROM analysis
)
SELECT
    year,
    pain_quintile,                                -- 1 = economy improved most, 5 = worsened most
    COUNT(*)                                      AS counties,
    ROUND(AVG(d_unemp)::NUMERIC, 2)               AS avg_unemp_change,
    ROUND(100 * SUM(inc_swing_rel_natl * two_party_votes)
                / SUM(two_party_votes), 2)        AS weighted_rel_swing_pts
FROM bucketed
GROUP BY year, pain_quintile;

-- Q4. Unemployment vs. income growth: which signal tracks the vote better?
CREATE VIEW q4_unemp_vs_income AS
SELECT
    year,
    ROUND(CORR(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 3)    AS corr_unemp,
    ROUND(CORR(inc_swing_rel_natl, inc_growth_rel_natl)::NUMERIC, 3) AS corr_income_growth
FROM analysis
WHERE income_growth_pct IS NOT NULL
GROUP BY year;

-- Q5. Has the economy mattered less as politics polarized?
CREATE VIEW q5_by_era AS
SELECT
    CASE WHEN year <= 2012 THEN '2004-2012' ELSE '2016-2024' END              AS era,
    COUNT(*)                                                                  AS county_elections,
    ROUND(CORR(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 3)            AS corr_unemp,
    ROUND(100 * REGR_SLOPE(inc_swing_rel_natl, d_unemp_rel_natl)::NUMERIC, 2) AS swing_pts_per_1pt_unemp
FROM analysis
GROUP BY 1;

-- Q6. Storytelling: the larger counties that broke the pattern most each year.
--     Residual = actual relative swing minus what that year's trend line predicts.
CREATE VIEW q6_surprises AS
WITH fit AS (
    SELECT year,
           REGR_SLOPE(inc_swing_rel_natl, d_unemp_rel_natl)     AS b,
           REGR_INTERCEPT(inc_swing_rel_natl, d_unemp_rel_natl) AS a
    FROM analysis
    GROUP BY year
),
scored AS (
    SELECT an.year, an.county_name, an.state_po, an.d_unemp, an.inc_swing,
           an.inc_swing_rel_natl - (f.a + f.b * an.d_unemp_rel_natl) AS residual
    FROM analysis an
    JOIN fit f USING (year)
    WHERE an.two_party_votes >= 50000             -- recognizable counties
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY year ORDER BY ABS(residual) DESC) AS surprise_rank
    FROM scored
)
SELECT year, surprise_rank, county_name, state_po,
       ROUND(d_unemp::NUMERIC, 1)          AS unemp_change,
       ROUND(100 * inc_swing::NUMERIC, 1)  AS incumbent_swing_pts,
       ROUND(100 * residual::NUMERIC, 1)   AS residual_pts
FROM ranked
WHERE surprise_rank <= 5;

\echo '=== Q1: local unemployment change vs. swing against the incumbent, by year'
SELECT * FROM q1_by_year ORDER BY year;
\echo '=== Q2: same, within states'
SELECT * FROM q2_within_state ORDER BY year;
\echo '=== Q3: swing by economic-pain quintile'
SELECT * FROM q3_quintiles ORDER BY year, pain_quintile;
\echo '=== Q4: unemployment vs. income growth'
SELECT * FROM q4_unemp_vs_income ORDER BY year;
\echo '=== Q5: before vs. after 2016'
SELECT * FROM q5_by_era ORDER BY era;
\echo '=== Q6: biggest surprises'
SELECT * FROM q6_surprises ORDER BY year, surprise_rank;
