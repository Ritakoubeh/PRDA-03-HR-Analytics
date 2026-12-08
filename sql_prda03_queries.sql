/* PRDA-03 HR Analytics | Step 2: DB access verification | 2026-11-26 */

show databases;
use project_hr_analytics;
show tables;

-- Row-count check: the brief documents 22,214 records
select count(*) from HR;

/* PRDA-03 HR Analytics | Step 3: Table structure inspection | 2026-11-27 */
DESCRIBE HR;

/* PRDA-03 HR Analytics | Step 4: Data quality validation | 2026-11-27 */

-- Check 1: id uniqueness — validates COUNT(*) as the employees figure
select count(*) as total_rows,
       count(distinct id) as distinct_ids,
       count(*) - count(distinct id) as duplicate_ids
from HR;

-- Check 2: sample terminated dates — discover the stored format
select termdate
from HR
where termdate is not null and trim(termdate) <> ''
limit 20;

-- NOTE (2026-11-30): this check applies the INITIAL status rule (blank termdate = Active).
-- The definition was revised in the "Status definition update" section at the end of this file.
-- Check 3: active vs terminated — defines the scope of the employees KPI
select sum(case when termdate is null or trim(termdate) = '' then 1 else 0 end) as active_employees,
       sum(case when termdate is not null and trim(termdate) <> '' then 1 else 0 end) as terminated_employees
from HR;

-- Check 4: location categories — actual labels used by the WFH/HQ KPI
select location, count(*) as cnt
from HR
group by location
order by cnt desc;

-- Check 5: gender categories — expected values for the donut chart
select gender, count(*) as cnt
from HR
group by gender
order by cnt desc;

-- Check 6: missing values in the two categorical KPI fields
select sum(case when location is null or trim(location) = '' then 1 else 0 end) as missing_location,
       sum(case when gender is null or trim(gender) = '' then 1 else 0 end) as missing_gender
from HR;

-- Check 7: Age range sanity — supports the average-age KPI
select min(Age) as min_age, max(Age) as max_age, round(avg(Age), 2) as avg_age
from HR;

-- Check 8: category counts — expected number of bars in each bar chart
select count(distinct location_state) as state_categories,
       count(distinct department) as department_categories,
       count(distinct race) as race_categories
from HR;

-- Check 9: sample hire_date — discover the actual date format
select hire_date
from HR
limit 20;

-- Check 10: hire_date parse failures — format taken from Check 9 sample
select sum(str_to_date(hire_date, '%d-%m-%Y') is null) as unparsed_hire_dates
from HR;

/* PRDA-03 HR Analytics | Step 5: Reference KPI queries | 2026-11-27 */

-- NOTE (2026-11-30): this query uses the INITIAL status rule (blank termdate = Active).
-- Superseded by "KPI 1 v2" in the Step 6 revision section below; kept for traceability.
select count(*) as total_employees,
sum(case when termdate is null or trim(termdate) = '' then 1 else 0 end) as active_employees,
sum(case when termdate is not null and trim(termdate) <> '' then 1 else 0 end) as terminated_employees
from HR;

-- KPI 2: remote vs headquarters percentage — labels from Step 4 Check 4
select round(100.0 * sum(case when location = 'Remote' then 1 else 0 end) / count(*), 2) as pct_remote,
       round(100.0 * sum(case when location = 'Headquarters' then 1 else 0 end) / count(*), 2) as pct_headquarters
from HR;

-- KPI 3: average age (same base)
select round(avg(Age), 2) as average_age
from HR;

-- Reference: hires per year — the ground truth for the line chart
select year(str_to_date(hire_date, '%d-%m-%Y')) as hire_year,
count(*) as hires
from HR
group by hire_year
order by hire_year;

/* PRDA-03 HR Analytics | Step 6: reference queries for dashboard visuals | 2026-11-29 */

-- Reference: gender distribution — ground truth for the donut chart
select gender,
count(*) as employees,
round(100.0 * count(*) / (select count(*) from HR), 2) as pct
from HR
group by gender
order by employees desc;

-- Reference: employees by department
select department, count(*) as employees
from HR
group by department
order by employees desc;

-- Reference: employees by job title
select jobtitle, count(*) as employees
from HR
group by jobtitle
order by employees desc;

-- Reference: employees by state
select location_state, count(*) as employees
from HR
group by location_state
order by employees desc;

-- Reference: employees by race
select race, count(*) as employees
from HR
group by race
order by employees desc;

/* ------------------------------------------------------------------ */
/* PRDA-03 HR Analytics | Status definition update (data quality)     */
/* Analysis date fixed at 2026-11-30 | added 2026-11-30               */
/* Future-dated termdate values (1,004 records, 2026-2041) were found */
/* in the source data. Decision: any termdate after the analysis date */
/* is treated as not yet effective, so the employee is still Active.  */
/* This supersedes KPI 1 in the Step 5 section.                       */
/* ------------------------------------------------------------------ */

-- 1. Future termdate check: total count
select count(*) as future_terminations
from HR
where termdate is not null
  and str_to_date(left(termdate, 10), '%Y-%m-%d') > '2026-11-30';

-- 2. Future termdate check: distribution by year
select left(termdate, 4) as term_year, count(*) as employees
from HR
where termdate is not null
  and str_to_date(left(termdate, 10), '%Y-%m-%d') > '2026-11-30'
group by left(termdate, 4)
order by term_year;

-- 3. KPI 1 v2 — workforce split under the updated definition
-- NOTE: in this table active employees have an EMPTY-STRING termdate (''), not NULL.
-- The conditions below treat empty and NULL identically (both mean Active).
select
  count(*) as total_employees,
  sum(case when termdate is null or trim(termdate) = '' or str_to_date(left(termdate, 10), '%Y-%m-%d') > '2026-11-30' then 1 else 0 end) as active_employees,
  sum(case when termdate is not null and trim(termdate) <> '' and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30' then 1 else 0 end) as terminated_employees
from HR;

-- 4. Future-dated termdate values (raw values, December 2026 onward)
select termdate, count(*) as employees
from HR
where termdate is not null
  and left(termdate, 10) >= '2026-12-01'
group by termdate
order by termdate;

-- 5. Verification: how are blank termdates actually stored?
select
  sum(case when termdate is null then 1 else 0 end) as null_rows,
  sum(case when termdate = '' then 1 else 0 end) as empty_string_rows,
  sum(case when termdate is not null and termdate <> '' then 1 else 0 end) as real_date_rows
from HR;

/* PRDA-03 HR Analytics | Step 7: diagnostic analysis | 2026-11-30 */

-- D1: terminations per year (actual, on or before the analysis date)
select left(termdate, 4) as term_year, count(*) as terminations
from HR
where termdate is not null
  and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
group by left(termdate, 4)
order by term_year;

-- D2: terminations by department (actual terminations only)
select department, count(*) as terminations
from HR
where termdate is not null
  and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
group by department
order by terminations desc;

-- D3: tenure profile of terminated employees (years from hire to termination)
-- if min_tenure is NEGATIVE it is a data issue (termination before hire) — report it
select round(avg(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'), str_to_date(left(termdate, 10), '%Y-%m-%d'))), 2) as avg_tenure_years,
       min(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'), str_to_date(left(termdate, 10), '%Y-%m-%d'))) as min_tenure,
       max(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'), str_to_date(left(termdate, 10), '%Y-%m-%d'))) as max_tenure
from HR
where termdate is not null
  and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30';
  
  -- D4: average age — active vs terminated (final definition)
select
  case when termdate is null or trim(termdate) = '' or str_to_date(left(termdate, 10), '%Y-%m-%d') > '2026-11-30' then 'Active' else 'Terminated' end as status,
  count(*) as employees,
  round(avg(Age), 2) as avg_age
from HR
group by status
order by status;

-- D5: termination rate by department (normalizes D2 by headcount)
select h.department, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select department, count(*) as headcount from HR group by department) h
join (select department, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by department) t
  on h.department = t.department
order by termination_rate_pct desc;

-- D6: termination rate by job title (top 15 by termination count)
select h.jobtitle, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select jobtitle, count(*) as headcount from HR group by jobtitle) h
join (select jobtitle, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by jobtitle) t
  on h.jobtitle = t.jobtitle
order by t.terminations desc
limit 15;

-- ============================================================
-- BLOCK: Birthdate & Age validation series (D7a - D7e)
-- As-of date: 2026-11-30 (locked)
-- ============================================================

-- D7a: discover birthdate stored format — same methodology as Check 2 and Check 9
-- NOTE: already executed earlier — evidence confirmed DD-MM-YYYY (day-first),
-- proven by values like 29-06-1984 / 14-09-1982 where day > 12.
-- Kept here for file completeness; no need to re-run.
select birthdate from HR limit 20;

-- D7b: which reference date does the Age column actually match?
-- Hypotheses: age at hire | age as-of 2026-11-30 | static snapshot (dataset creation ~2024)
-- Decision rule: whichever avg_diff is closest to 0 defines what Age means.
select
  count(*) as valid_rows,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          str_to_date(hire_date, '%d-%m-%Y')) - Age), 2) as avg_diff_vs_hire,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          date('2026-11-30')) - Age), 2) as avg_diff_vs_asof,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          date('2024-01-01')) - Age), 2) as avg_diff_vs_2024
from HR
where trim(birthdate) <> '' and trim(cast(Age as char)) <> '' and trim(hire_date) <> '';

-- D7c: age AT termination — computed from birthdate + termdate
-- (the Age column is static, so it can never tell us the age at termination)
select
  count(*) as terminated_rows,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          str_to_date(left(termdate, 10), '%Y-%m-%d'))), 2) as avg_age_at_termination,
  min(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as min_age_at_term,
  max(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as max_age_at_term
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30';

-- D7d: evidence sample — the suspicious rows themselves (worst cases first)
-- Empty set = clean data (still a result — document it).
select id, birthdate, hire_date, termdate,
       str_to_date(birthdate, '%d-%m-%Y') as parsed_birth,
       str_to_date(hire_date, '%d-%m-%Y') as parsed_hire,
       str_to_date(left(termdate, 10), '%Y-%m-%d') as parsed_term,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(hire_date, '%d-%m-%Y')) as age_at_hire,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(left(termdate, 10), '%Y-%m-%d')) as age_at_term
from HR
where str_to_date(birthdate, '%d-%m-%Y') is null
   or str_to_date(hire_date, '%d-%m-%Y') is null
   or timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(hire_date, '%d-%m-%Y')) < 18
   or (termdate is not null and trim(termdate) <> ''
       and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
       and str_to_date(left(termdate, 10), '%Y-%m-%d') < str_to_date(hire_date, '%d-%m-%Y'))
   or (termdate is not null and trim(termdate) <> ''
       and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
       and timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                         str_to_date(left(termdate, 10), '%Y-%m-%d')) < 18)
order by age_at_hire asc
limit 30;

-- D7e: full cross-field consistency audit (all rows, no filters)
-- CONTROL VALUE: future_term_rows must equal 1004. Everything else should be 0.
select
  count(*) as total_rows,
  -- field validity
  sum(str_to_date(birthdate, '%d-%m-%Y') is null) as unparsable_birthdate,
  sum(str_to_date(hire_date, '%d-%m-%Y') is null) as unparsable_hire_date,
  sum(termdate is not null and trim(termdate) <> ''
      and str_to_date(left(termdate, 10), '%Y-%m-%d') is null) as unparsable_termdate,
  -- known artifact (control value: must equal 1004)
  sum(termdate is not null and trim(termdate) <> ''
      and str_to_date(left(termdate, 10), '%Y-%m-%d') > date('2026-11-30')) as future_term_rows,
  -- temporal logic violations
  sum(str_to_date(hire_date, '%d-%m-%Y') > date('2026-11-30')) as hire_after_asof,
  sum(str_to_date(birthdate, '%d-%m-%Y') > str_to_date(hire_date, '%d-%m-%Y')) as birth_after_hire,
  sum(termdate is not null and trim(termdate) <> ''
      and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      and str_to_date(left(termdate, 10), '%Y-%m-%d') < str_to_date(hire_date, '%d-%m-%Y')) as term_before_hire,
  -- age plausibility violations
  sum(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(hire_date, '%d-%m-%Y')) < 18) as hired_under_18,
  sum(termdate is not null and trim(termdate) <> ''
      and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      and timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                        str_to_date(left(termdate, 10), '%Y-%m-%d')) < 18) as term_under_18
from HR;

-- D7e-verify: family membership of the 5 terminated D7d sample rows (helper, not documentation)
-- Verified result: 16-0237927 (age_at_term = 20) -> in_term_under_18 = 0;
-- the other four rows -> in_term_under_18 = 1. Confirms the D7e wording.
select id, birthdate, hire_date, termdate,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(hire_date, '%d-%m-%Y')) as age_at_hire,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(left(termdate, 10), '%Y-%m-%d')) as age_at_term,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(hire_date, '%d-%m-%Y')) < 18 as in_hired_under_18,
       timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                     str_to_date(left(termdate, 10), '%Y-%m-%d')) < 18 as in_term_under_18
from HR
where id in ('62-1036376', '39-8448824', '02-8349881',
             '16-0237927', '19-0758455');

-- D7f: re-anchor age to the locked as-of date (2026-11-30) + legacy Age column consistency
select
  count(*) as total_rows,
  sum(str_to_date(birthdate, '%d-%m-%Y') > date('2026-11-30')) as birth_after_asof,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          date('2026-11-30'))), 2) as avg_age_asof_all,
  round(avg(case when termdate is null or trim(termdate) = ''
                  or str_to_date(left(termdate, 10), '%Y-%m-%d') > date('2026-11-30')
                 then timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                                    date('2026-11-30')) end), 2) as avg_age_asof_active,
  sum(abs(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                        date('2024-01-01')) - Age) > 2) as age_col_inconsistent_rows,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          str_to_date(hire_date, '%d-%m-%Y'))), 2) as avg_age_at_hire_all,
  sum(str_to_date(birthdate, '%d-%m-%Y') > str_to_date(hire_date, '%d-%m-%Y')
      and termdate is not null and trim(termdate) <> ''
      and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30') as born_after_hire_terminated
from HR;

-- D7g: sensitivity check — age at termination excluding implausible under-18 records
select
  count(*) as terminated_rows_excl,
  round(avg(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                          str_to_date(left(termdate, 10), '%Y-%m-%d'))), 2) as avg_age_at_term_excl,
  min(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as min_age_at_term_excl,
  max(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as max_age_at_term_excl
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
  and timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d')) >= 18;

-- D7h (optional evidence): under-18 hires by hire year — shows the generator artifact pattern
select
  year(str_to_date(hire_date, '%d-%m-%Y')) as hire_year,
  count(*) as hires_total,
  sum(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(hire_date, '%d-%m-%Y')) < 18) as hires_under_18,
  round(100.0 * sum(timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                                  str_to_date(hire_date, '%d-%m-%Y')) < 18) / count(*), 2) as under18_pct
from HR
group by hire_year
order by hire_year;

-- ============================================================
-- BLOCK: Extended diagnostics (D8 - D12) + D10s sensitivity + D6b companion
-- As-of date: 2026-11-30 (locked) | Terminated = termdate <= 2026-11-30
-- Rate = terminations / all employees ever recorded in the group
-- ============================================================

-- D8: termination rate by state (same normalization pattern as D5)
select h.location_state, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select location_state, count(*) as headcount from HR group by location_state) h
join (select location_state, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by location_state) t
  on h.location_state = t.location_state
order by termination_rate_pct desc;

-- D9: termination rate by work location type (Remote vs HQ)
select h.location, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select location, count(*) as headcount from HR group by location) h
join (select location, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by location) t
  on h.location = t.location
order by termination_rate_pct desc;

-- D10: tenure summary (completed years from hire to termination, terminated cohort only)
select
  count(*) as terminated_rows,
  round(avg(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                          str_to_date(left(termdate, 10), '%Y-%m-%d'))), 2) as avg_tenure_years,
  min(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as min_tenure_years,
  max(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as max_tenure_years
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30';

-- D10b: tenure bands for terminated employees
select
  case
    when timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                       str_to_date(left(termdate, 10), '%Y-%m-%d')) < 1 then '00. Under 1 year'
    when timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                       str_to_date(left(termdate, 10), '%Y-%m-%d')) <= 2 then '01. 1-2 years'
    when timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                       str_to_date(left(termdate, 10), '%Y-%m-%d')) <= 4 then '02. 3-4 years'
    when timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                       str_to_date(left(termdate, 10), '%Y-%m-%d')) <= 9 then '03. 5-9 years'
    else '04. 10+ years'
  end as tenure_band,
  count(*) as employees
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
group by tenure_band
order by tenure_band;

-- D10s (sensitivity): tenure of terminated excluding synthetic under-18-hire rows
-- Companion to D7g. Difference vs D10 avg = artifact distortion in tenure.
-- (This slot replaces the old D10c, whose check now lives inside D7e — result: 0)
select
  count(*) as terminated_rows_excl,
  round(avg(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                          str_to_date(left(termdate, 10), '%Y-%m-%d'))), 2) as avg_tenure_excl,
  min(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as min_tenure_excl,
  max(timestampdiff(year, str_to_date(hire_date, '%d-%m-%Y'),
                    str_to_date(left(termdate, 10), '%Y-%m-%d'))) as max_tenure_excl
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
  and timestampdiff(year, str_to_date(birthdate, '%d-%m-%Y'),
                    str_to_date(hire_date, '%d-%m-%Y')) >= 18;

-- D11a: discovery — how are termdate values stored (do all carry a time part)?
select length(termdate) as stored_length, count(*) as rows_count
from HR
where termdate is not null and trim(termdate) <> ''
group by stored_length
order by stored_length;

-- D11b: time-of-day of terminations (UTC hour stored inside termdate)
-- Safe even if D11a shows mixed lengths — short values land in their own bucket
select
  case
    when length(trim(termdate)) < 19 then '04. No time component'
    when cast(substring(termdate, 12, 2) as unsigned) between 0 and 5 then '00. Night 00-05 UTC'
    when cast(substring(termdate, 12, 2) as unsigned) between 6 and 11 then '01. Morning 06-11 UTC'
    when cast(substring(termdate, 12, 2) as unsigned) between 12 and 17 then '02. Afternoon 12-17 UTC'
    else '03. Evening 18-23 UTC'
  end as utc_period,
  count(*) as terminations
from HR
where termdate is not null and trim(termdate) <> ''
  and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
group by utc_period
order by utc_period;

-- D12: termination rate by gender (treat Non-Conforming carefully — only 2.72% of records)
select h.gender, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select gender, count(*) as headcount from HR group by gender) h
join (select gender, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by gender) t
  on h.gender = t.gender
order by h.headcount desc;

-- D6b (optional companion to D6): highest termination rates among titles
-- with at least 300 employees — removes the "sorted by count" bias of D6
select h.jobtitle, h.headcount, t.terminations,
       round(100.0 * t.terminations / h.headcount, 2) as termination_rate_pct
from (select jobtitle, count(*) as headcount from HR group by jobtitle) h
join (select jobtitle, count(*) as terminations from HR
      where termdate is not null and trim(termdate) <> ''
        and str_to_date(left(termdate, 10), '%Y-%m-%d') <= '2026-11-30'
      group by jobtitle) t
  on h.jobtitle = t.jobtitle
where h.headcount >= 300
order by termination_rate_pct desc
limit 15;

SELECT id, birthdate, hire_date
FROM HR
WHERE str_to_date(birthdate, '%d-%m-%Y') > str_to_date(hire_date, '%d-%m-%Y')
LIMIT 5;