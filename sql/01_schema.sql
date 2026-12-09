/* 01_schema.sql - raw tables and lookup tables
   Everything lives in its own schema so a rebuild is one DROP. */

DROP SCHEMA IF EXISTS econvote CASCADE;
CREATE SCHEMA econvote;
SET search_path TO econvote;

-- Raw tables mirror the clean CSVs exactly (see prep/prepare_data.py)
CREATE TABLE raw_president (
    year            INT,
    state_po        CHAR(2),
    county_name     TEXT,
    county_fips     CHAR(5),    -- text, not a number: '01001' keeps its leading zero
    candidate       TEXT,
    party           TEXT,
    candidatevotes  INT,
    mode            TEXT        -- 'TOTAL', or a vote method (ELECTION DAY, ABSENTEE...)
);

CREATE TABLE raw_laus (
    fips            CHAR(5),
    year            INT,
    labor_force     INT,
    employed        INT,
    unemployed      INT,
    unemp_rate      NUMERIC(5,2)
);

CREATE TABLE raw_income (
    fips            CHAR(5),
    year            INT,
    pc_income       NUMERIC(12,2)
);

-- Party holding the White House going into each election
CREATE TABLE incumbent_party (
    year   INT PRIMARY KEY,
    party  TEXT NOT NULL CHECK (party IN ('DEMOCRAT', 'REPUBLICAN'))
);
INSERT INTO incumbent_party VALUES
  (2000,'DEMOCRAT'),(2004,'REPUBLICAN'),(2008,'REPUBLICAN'),
  (2012,'DEMOCRAT'),(2016,'DEMOCRAT'),(2020,'REPUBLICAN'),(2024,'DEMOCRAT');

-- Counties whose FIPS code changed: map old codes to the current one so a
-- county is the same unit in every year
CREATE TABLE fips_crosswalk (
    old_fips  CHAR(5) PRIMARY KEY,
    new_fips  CHAR(5) NOT NULL,
    note      TEXT
);
INSERT INTO fips_crosswalk VALUES
  ('46113','46102','Shannon County SD renamed Oglala Lakota County (2015)'),
  ('51515','51019','Bedford city VA merged into Bedford County (2013)');
