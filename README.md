# Post-Discharge Outreach Analytics

[![dbt build](https://github.com/asdfwxy/post-discharge-outreach-analytics/actions/workflows/dbt.yml/badge.svg)](https://github.com/asdfwxy/post-discharge-outreach-analytics/actions/workflows/dbt.yml)

**Do hospitals that prepare patients better for discharge have fewer Medicare readmission penalties, and which parts of the patient experience matter most?**

This project links patient-experience surveys (HCAHPS) to the Medicare Hospital Readmissions Reduction Program (HRRP) for more than 2,500 U.S. hospitals over the **same three-year measurement period**. It is built as a tested dbt + DuckDB pipeline on public CMS and CDC data, tests whether the relationship survives controls for community social risk and hospital characteristics, and ends in an interactive Tableau dashboard. The analysis looks at the question from the side of a patient-engagement company deciding where post-discharge outreach is most likely to reduce readmissions.

---

## Dashboard

[![Dashboard: Patient Experience vs. Medicare Readmissions](dashboards/overview.png)](https://public.tableau.com/app/profile/xinyi.wu8392/viz/PatientExperiencevsMedicareReadmissions/Overview)

**[Open the interactive dashboard on Tableau Public →](https://public.tableau.com/app/profile/xinyi.wu8392/viz/PatientExperiencevsMedicareReadmissions/Overview)** (hover over any hospital to see its name and state)

---

## Key findings

Across **2,528 hospitals** with reliable survey and readmission data (July 2021 – June 2024):

**1. Hospitals with better care transitions have fewer excess readmissions, in a steady gradient.**

| Care-transition quartile | Hospitals | Top-box range (%) | Avg. excess readmission ratio | Avg. conditions with excess readmissions (of 6) |
|---|---|---|---|---|
| Q1 (lowest) | 632 | 26.8 – 45.3 | 1.018 | 2.53 |
| Q2 | 632 | 45.3 – 48.7 | 1.002 | 2.19 |
| Q3 | 632 | 48.7 – 52.0 | 0.999 | 2.08 |
| Q4 (highest) | 632 | 52.0 – 90.1 | 0.989 | 1.80 |

Bottom-quartile hospitals had excess readmissions in **2.53** of the six HRRP conditions on average, versus **1.80** in the top quartile, about 29% fewer. The ratio falls at every step from Q1 to Q4.

**2. Discharge communication matters most; the hospital environment matters least.**

| HCAHPS dimension | Correlation with excess readmission ratio (r) |
|---|---|
| Discharge information | −0.298 |
| Care transition | −0.242 |
| Doctor communication | −0.239 |
| Would recommend | −0.235 |
| Overall rating (9–10) | −0.235 |
| Nurse communication | −0.208 |
| Communication about medicines | −0.187 |
| Staff responsiveness | −0.172 |
| Cleanliness | −0.135 |
| Quietness | −0.102 |

The two dimensions most strongly linked to readmissions are both about whether patients leave the hospital prepared. Environment measures (cleanliness, quietness) show the weakest link.

**3. The relationship holds after controlling for community social risk and hospital characteristics.**

Hospitals in poorer communities could score worse on both measures, so the raw correlation might just reflect where a hospital is. To test this, the excess readmission ratio (expressed as % above expected) was regressed on each survey measure, adding nine county social-risk indicators (CDC PLACES: food and housing insecurity, lack of transportation, loneliness, SNAP receipt, uninsured, disability, diabetes, COPD) and hospital type, ownership and size. Coefficients are per 1 standard deviation of the survey score, with robust (HC3) standard errors.

| Sample | Hospitals | Care transition | Discharge information |
|---|---|---|---|
| Main: all controls | 1,812 | −0.94 [−1.19, −0.68] | −1.08 [−1.35, −0.80] |
| Robustness A: 4 broadly available county measures | 2,360 | −0.99 [−1.19, −0.78] | −1.24 [−1.47, −1.02] |
| Robustness B: hospital characteristics only | 2,528 | −1.03 [−1.23, −0.84] | −1.32 [−1.52, −1.13] |

*Percentage-point change in excess readmissions per 1-SD higher survey score, fully adjusted model; 95% confidence intervals in brackets; all p < 0.001.*

- Adding the controls reduced the care-transition coefficient by only about 23% (from −1.21 to −0.94 in the main sample), so most of the association is **not** explained by community poverty or hospital type.
- Results are nearly identical across three samples. This matters because five of the county measures are missing for 11 states (including Texas and Florida) that did not field CDC's optional social-needs survey module; dropping those states does not change the conclusion.
- Discharge information stays the stronger predictor in every specification.
- The models explain about 10% of the variation in readmissions (R² ≈ 0.10): patient experience is one meaningful lever among many.

### What this means for post-discharge outreach

- **Where to focus:** hospitals in the lowest care-transition quartile carry the most excess readmissions, so they are the strongest candidates for outreach programs. `mart_hospital_benchmark` flags them, together with each hospital's readmission percentile among peers of the same state and hospital type.
- **What to focus on:** the content with the strongest link to readmissions is discharge information and care-transition support (what to do at home, who to call, how to manage medicines), not the inpatient stay itself. This holds after adjusting for the community a hospital serves.

These are adjusted associations across hospitals, not causal effects. See [Limitations](#limitations).

---

## Data

All data are public. No patient-level data are used.

| Source | Content | Measurement period | Rows | Grain |
|---|---|---|---|---|
| [CMS HCAHPS archive](https://data.cms.gov/provider-data/archived-data/hospitals) (3 releases) | Patient-experience survey | Jul 2021 – Jun 2024 | 1,340,688 | release × hospital × survey answer |
| [CMS Hospital Readmissions Reduction Program](https://data.cms.gov/provider-data/dataset/9n3s-kdb3) | Excess readmission ratio by condition | Jul 2021 – Jun 2024 | 18,330 | hospital × condition |
| [CMS Hospital General Information](https://data.cms.gov/provider-data/) | Type, ownership, location, star rating | Current | 5,435 | hospital |
| [CMS HCAHPS – Hospital](https://data.cms.gov/provider-data/dataset/dgck-syfz) (current) | Patient-experience survey | Jan 2025 – Dec 2025 | 512,209 | hospital × survey answer |
| [CDC PLACES – County Data](https://data.cdc.gov/d/i46a-9kgh) | Health and social-need prevalence estimates | 2025 release | 3,143 | county |

### Aligning the measurement periods

The current HCAHPS release covers calendar 2025, while the readmission data cover July 2021 – June 2024. Comparing them directly would relate *later* patient experience to *earlier* readmissions.

Instead, the analysis uses three archived HCAHPS releases whose measurement periods tile the readmission window exactly:

| Archive release | HCAHPS period |
|---|---|
| April 2023 | Jul 2021 – Jun 2022 |
| April 2024 | Jul 2022 – Jun 2023 |
| April 2025 | Jul 2023 – Jun 2024 |

Each hospital's scores are averaged across the three periods, weighted by the number of completed surveys. A side benefit: the older survey version still includes the **Care Transition** measure, which asks whether patients understood how to manage their care after discharge. It was dropped in the 2025 survey redesign.

The 2025 release is modeled separately (`stg_cms__hcahps`) as the current hospital profile.

### Linking hospitals to counties

CMS records only a county *name* for each hospital, so hospitals are matched to CDC counties on state + a normalized name key (`county_key` macro: "St. Louis" and "SAINT LOUIS" both become `STLOUIS`). Three refinements raised the match rate in the analysis sample to **99%**:

- **Independent cities:** Baltimore, St. Louis and four Virginia cities share a name with a county in the same state. A uniqueness test caught the collision; cities (FIPS county code ≥ 510) that share a name get a `CITY` suffix.
- **Virginia city suffixes:** "NORFOLK CITY" in CMS is matched to "Norfolk" in CDC when no exact match exists.
- **Manual overrides:** a dbt seed (`county_name_overrides.csv`) fixes five names that are abbreviated or misspelled in CMS (e.g. "E. BATON ROUGE", "JEFFRSON DAVIS").

The 25 Connecticut hospitals in the sample use the population-weighted state average, because CDC now reports Connecticut by planning regions, which do not map to the counties CMS uses. Each hospital carries an `sdoh_match_level` flag.

---

## Approach

```
CMS / CDC CSVs ──► DuckDB ──► dbt: staging ──► intermediate ──► marts ──► regression ──► Tableau
                         (clean, type)   (pivot, roll up)  (one row per hospital)
```

**Stack:** Python (pandas, statsmodels), SQL, DuckDB, dbt-core with dbt-duckdb, Tableau Public, Git/GitHub.

### dbt models

| Layer | Model | Grain | What it does |
|---|---|---|---|
| staging | `stg_cms__hospital_info` | hospital | Clean hospital attributes |
| staging | `stg_cms__hrrp` | hospital × condition | Cast ratios and dates; extract condition code |
| staging | `stg_cms__hcahps` | hospital × measure | Clean the 2025 survey (long format) |
| staging | `stg_cms__hcahps_archive` | release × hospital × measure | Union the three archived releases |
| staging | `stg_cdc__places_county` | county | Select nine county measures; build a collision-free county key |
| seed | `county_name_overrides` | county name | Manual fixes for misspelled or abbreviated CMS county names |
| intermediate | `int_hcahps_hrrp_period` | hospital | Pivot to wide format; survey-weight across periods |
| intermediate | `int_hrrp_by_hospital` | hospital | Pivot readmission ratios by condition; composite score |
| intermediate | `int_hospital_county_sdoh` | hospital | Match each hospital to its county (override → exact → city suffix → state average) |
| marts | `mart_hospital_benchmark` | hospital | Join everything; analysis-sample flag; quartiles; peer percentiles; county social risk |

### Design choices

- **Read everything as text, then cast explicitly.** Automatic type detection turned ZIP codes into integers and dropped leading zeros (`02903` → `2903`), and turned alphanumeric facility IDs into nulls. All columns are read as `VARCHAR` and converted with `try_cast`, so suppressed values such as "Not Available" become `NULL` instead of failing the load.
- **Pivot with Jinja, not copy-paste.** Survey measures are defined once in a dictionary and the SQL is generated in a loop, so adding a measure is a one-line change.
- **Reusable macros.** `weighted_avg()` ignores periods where a measure is missing (used for survey-weighted HCAHPS and population-weighted state averages); `county_key()` normalizes county names on both sides of the join.
- **Composite readmission score uses a simple mean across conditions.** Discharge counts are suppressed for about 30% of condition rows, so weighting by discharges would silently drop data.
- **Analysis sample:** hospitals with HCAHPS data in all three periods, at least 300 completed surveys in total, and readmission ratios for at least two conditions (2,528 of 5,435 hospitals).

### Data quality

`dbt build` runs every model together with its tests, locally and in GitHub Actions on every push and pull request (the full pipeline is rebuilt from the raw downloads each time):

- primary keys are unique and not null at every layer, including composite keys such as hospital × measure × release;
- condition codes and quartiles only take expected values;
- every hospital in the mart exists in the hospital dimension (`relationships` test);
- county keys are unique within each state, which caught the independent-city collisions before they could duplicate hospitals in the join;
- sanity check: the mean excess readmission ratio is 1.002, matching its definition (national expected = 1.0).

---

## Limitations

- **Correlation, not causation.** An r of −0.30 is a moderate association. Better-resourced hospitals may perform well on both measures.
- **Residual confounding.** The regressions control for county social risk and hospital characteristics, but unmeasured factors (e.g. staffing, hospital finances, the patients' own circumstances) could still drive both measures.
- **County-level proxies.** Social risk is measured for the county, not for each hospital's patients. Connecticut hospitals use state averages, and five social-needs measures are unavailable for 11 states; the robustness samples show this does not change the conclusion.
- **Survey-version change.** The 2025 HCAHPS redesign changed several measures, so the time-aligned analysis uses only measures from the pre-2025 survey.
- **Hospital-level analysis.** Findings describe hospitals, not individual patients.

---

## Repository structure

```
├── scripts/
│   ├── download.py                  # download current + archived CMS files and CDC data, with a manifest
│   ├── extract_hcahps_archive.py    # extract HCAHPS from archive zips and report their periods
│   └── export_for_tableau.py        # export dashboard tables from DuckDB to CSV
├── analysis/
│   └── regression_sdoh.py           # OLS with county + hospital controls, robustness samples
├── outreach/                        # dbt project
│   ├── models/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   ├── seeds/county_name_overrides.csv
│   └── macros/                      # weighted_avg.sql, county_key.sql
├── dashboards/overview.png
├── .github/workflows/dbt.yml        # CI: download data, build all models, run all tests on every push / PR
└── requirements.txt
```

Raw data and the DuckDB file are not committed (`data/` is in `.gitignore`).

---

## Reproduce

Requires Python 3.12.

```bash
git clone https://github.com/asdfwxy/post-discharge-outreach-analytics.git
cd post-discharge-outreach-analytics
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# 1. Download current CMS / CDC files and the three archived HCAHPS releases
#    (writes data/raw/ and a manifest with sources and download dates)
python scripts/download.py

# 2. Extract hospital-level HCAHPS from the archives and report their periods
python scripts/extract_hcahps_archive.py

# 3. Build all models and run all tests
cd outreach && dbt build && cd ..

# 4. Regression with controls (prints results, saves data/exports/regression_results.csv)
python analysis/regression_sdoh.py

# 5. Export the dashboard tables
python scripts/export_for_tableau.py
```

---

## Data governance

The project uses only public, hospital-level data and does not process protected health information (PHI).
