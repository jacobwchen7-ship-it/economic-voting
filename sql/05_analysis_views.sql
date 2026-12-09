/* 05_analysis_views.sql - the analysis layer */

SET search_path TO econvote;

-- Swing toward the incumbent party, county by county.
-- Economic voting theory says voters reward or punish the party in power,
-- so the outcome is incumbent-party swing, not Democratic or Republican swing.
CREATE VIEW county_swing AS
WITH shares AS (
    SELECT year, fips, state_po, county_name,
           dem_votes + rep_votes                                    AS two_party_votes,
           dem_votes::NUMERIC / NULLIF(dem_votes + rep_votes, 0)    AS dem_share
    FROM county_votes
),
swings AS (
    SELECT s.*,
           dem_share - LAG(dem_share) OVER w   AS dem_swing,
           year      - LAG(year)      OVER w   AS gap
    FROM shares s
    WINDOW w AS (PARTITION BY fips ORDER BY year)
)
SELECT s.year, s.fips, s.state_po, s.county_name, s.two_party_votes,
       s.dem_share,
       s.dem_swing,
       s.dem_swing * CASE WHEN ip.party = 'DEMOCRAT' THEN 1 ELSE -1 END  AS inc_swing
FROM swings s
JOIN incumbent_party ip USING (year)
WHERE s.gap = 4;                       -- consecutive elections only


-- Which years measure the economy for each election.
-- Normally: election year vs. four years earlier. COVID breaks that: the
-- 2020 annual average is dominated by the pandemic spike. So 2020 uses
-- 2016 -> 2019 (the term before COVID), and 2024 uses 2019 -> 2024
-- (pre-pandemic baseline), keeping the spike out of both measures.
CREATE TABLE econ_window (
    election_year  INT PRIMARY KEY,
    start_year     INT NOT NULL,
    end_year       INT NOT NULL,
    note           TEXT
);
INSERT INTO econ_window VALUES
  (2004, 2000, 2004, NULL),
  (2008, 2004, 2008, NULL),
  (2012, 2008, 2012, NULL),
  (2016, 2012, 2016, NULL),
  (2020, 2016, 2019, 'ends before the COVID spike'),
  (2024, 2019, 2024, 'starts from the pre-COVID baseline');

-- Economic change over each election's window
CREATE VIEW county_econ_change AS
SELECT
    cur.fips,
    w.election_year                                               AS year,
    cur.unemp_rate - prev.unemp_rate                              AS d_unemp,
    100.0 * (cur.pc_income - prev.pc_income) / prev.pc_income     AS income_growth_pct
FROM econ_window w
JOIN county_econ cur  ON cur.year  = w.end_year
JOIN county_econ prev ON prev.fips = cur.fips
                     AND prev.year = w.start_year;


-- Analysis-ready view. Each measure is compared with the national average
-- for that year (and, in the stricter version, the state average), so the
-- national mood and state-level campaigns cancel out and what remains is
-- the LOCAL economic signal.
CREATE VIEW analysis AS
SELECT
    s.year, s.fips, s.state_po, s.county_name, s.two_party_votes,
    s.inc_swing,
    e.d_unemp,
    e.income_growth_pct,
    s.inc_swing         - AVG(s.inc_swing)         OVER (PARTITION BY s.year)              AS inc_swing_rel_natl,
    e.d_unemp           - AVG(e.d_unemp)           OVER (PARTITION BY s.year)              AS d_unemp_rel_natl,
    e.income_growth_pct - AVG(e.income_growth_pct) OVER (PARTITION BY s.year)              AS inc_growth_rel_natl,
    s.inc_swing         - AVG(s.inc_swing)         OVER (PARTITION BY s.year, s.state_po)  AS inc_swing_rel_state,
    e.d_unemp           - AVG(e.d_unemp)           OVER (PARTITION BY s.year, s.state_po)  AS d_unemp_rel_state
FROM county_swing s
JOIN county_econ_change e USING (fips, year)
WHERE s.two_party_votes >= 1000;       -- very small counties are noisy
