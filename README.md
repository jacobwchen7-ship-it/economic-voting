# Does Local Economic Pain Predict How Counties Vote?

> **One-sentence finding goes here once you have results.**
> Example shape: *"Across 2004–2024, a county whose unemployment rose 1 point more than the national average swung X points further against the incumbent party — but the effect fell by Y% after 2016."*

![Main chart](results/main_chart.png)

## Question
Economic voting theory says voters reward the party in power when times are good and punish it when times are bad. Does that hold at the **county** level? When a county's economy does worse than the country's, does it swing harder against the incumbent party?

## Data
| Source | What | Years |
|---|---|---|
| [MIT Election Data + Science Lab](https://dataverse.harvard.edu/dataset.xhtml?persistentId=doi:10.7910/DVN/VOQCHQ) | County presidential returns | 2000–2024 |
| [BLS Local Area Unemployment Statistics](https://www.bls.gov/lau/tables.htm) | County unemployment, annual averages | 2000–2024 |
| [BEA Regional Accounts, CAINC1](https://www.bea.gov/itable/regional-gdp-and-personal-income) | County per capita personal income | 2000–2024 |

All three are joined on 5-digit county FIPS codes. About 3,100 counties per election.

## Method
1. **Outcome:** swing toward the *incumbent* party (not D or R), election to election.
2. **Economic pain:** change in unemployment rate over the four-year term.
3. **Relative measures:** both are compared with the national (and, as a check, state) average for that year, so the national mood cancels out and only the *local* signal is left.
4. **Analysis in SQL:** correlations and regression slopes (`CORR`, `REGR_SLOPE`, `REGR_R2`), quintile comparisons (`NTILE`), and residuals to find counties that broke the pattern.

## Data cleaning decisions
- MIT reports some counties as one total per candidate and others split by voting method. The pipeline uses the total where it exists and sums the parts otherwise, so no votes are double counted.
- FIPS changes are handled with a crosswalk table (Shannon → Oglala Lakota County SD; Bedford city merged into Bedford County VA).
- **Excluded:** Alaska (reports by legislative district, not county) and Connecticut (BLS now reports by planning region). Some Virginia independent cities lack income data because BEA combines them with neighboring counties.
- Counties with fewer than 1,000 two-party votes are excluded as too noisy.

## Results
*(Paste your key tables and charts here, with one or two sentences each on what they show.)*

## Limitations
- This shows **correlation, not causation**: places whose economies struggle may differ in other ways.
- It compares **places, not people** (the ecological fallacy): a county swinging doesn't mean individual unemployed voters switched.
- Unemployment is one measure of economic pain; wages, prices and housing costs matter too.

## How to run it
```bash
python prep/prepare_data.py          # clean the raw downloads in data/raw/
createdb econvote
psql -d econvote -f run_all.sql      # build tables, run checks and analysis, export results/
```

## Project structure
```
prep/prepare_data.py     raw downloads -> clean CSVs
sql/01_schema.sql        tables and lookup tables
sql/02_load.sql          load CSVs
sql/03_clean.sql         dedupe votes, harmonize FIPS, build county-year tables
sql/04_checks.sql        data quality checks
sql/05_analysis_views.sql swing, economic change, relative measures
sql/06_questions.sql     the six research questions
sql/07_export.sql        results -> CSV
run_all.sql              runs everything in order
```
