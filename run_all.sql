/* run_all.sql - rebuild the whole project with one command.
   From the project root folder:
       psql -d econvote -f run_all.sql                                   */

\set ON_ERROR_STOP on
\echo '1/7 Creating schema...'
\ir sql/01_schema.sql
\echo '2/7 Loading data...'
\ir sql/02_load.sql
\echo '3/7 Cleaning...'
\ir sql/03_clean.sql
\echo '4/7 Running data quality checks...'
\ir sql/04_checks.sql
\echo '5/7 Building analysis views...'
\ir sql/05_analysis_views.sql
\echo '6/7 Answering the research questions...'
\ir sql/06_questions.sql
\echo '7/7 Exporting results...'
\ir sql/07_export.sql
\echo 'Done.'
