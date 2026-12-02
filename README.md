# Post-Discharge Outreach Analytics

**Do hospitals that prepare patients better for discharge have fewer Medicare readmission penalties, and which parts of the patient experience matter most?**

This project links patient-experience surveys (HCAHPS) to the Medicare Hospital Readmissions Reduction Program (HRRP) for more than 2,500 U.S. hospitals over the **same three-year measurement period**. It is built as a tested dbt + DuckDB pipeline on public CMS data and ends in an interactive Tableau dashboard. The analysis looks at the question from the side of a patient-engagement company deciding where post-discharge outreach is most likely to reduce readmissions.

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

### What this means for post-discharge outreach

- **Where to focus:** hospitals in the lowest care-transition quartile carry the most excess readmissions, so they are the strongest candidates for outreach programs. `mart_hospital_benchmark` flags them, together with each hospital's readmission percentile among peers of the same state and hospital type.
- **What to focus on:** the content with the strongest link to readmissions is discharge information and care-transition support (what to do at home, who to call, how to manage medicines), not the inpatient stay itself.

These are associations across hospitals, not causal effects. See [Limitations](#limitations).

---

## Data

All data are public. No patient-level data are used.

| Source | Content | Measurement period | Rows | Grain |
|---|---|---|---|---|
| [CMS HCAHPS archive](https://data.cms.gov/provider-data/archived-data/hospitals) (3 releases) | Patient-experience survey | Jul 2021 – Jun 2024 | 1,340,688 | release × hospital × survey answer |
| [CMS Hospital Readmissions Reduction Program](https://data.cms.gov/provider-data/dataset/9n3s-kdb3) | Excess readmission ratio by condition | Jul 2021 – Jun 2024 | 18,330 | hospital × condition |
| [CMS Hospital General Information](https://data.cms.gov/provider-data/) | Type, ownership, location, star rating | Current | 5,435 | hospital |
| [CMS HCAHPS – Hospital](https://data.cms.gov/provider-data/dataset/dgck-syfz) (current) | Patient-experience survey | Jan 2025 – Dec 2025 | 512,209 | hospital × survey answer |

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

---

## Approach

```
CMS CSVs ──► DuckDB ──► dbt: staging ──► intermediate ──► marts ──► analysis ──► Tableau
                         (clean, type)   (pivot, roll up)  (one row per hospital)
```

**Stack:** Python, SQL, DuckDB, dbt-core with dbt-duckdb, Tableau Public, Git/GitHub.

### dbt models

| Layer | Model | Grain | What it does |
|---|---|---|---|
| staging | `stg_cms__hospital_info` | hospital | Clean hospital attributes |
| staging | `stg_cms__hrrp` | hospital × condition | Cast ratios and dates; extract condition code |
| staging | `stg_cms__hcahps` | hospital × measure | Clean the 2025 survey (long format) |
| staging | `stg_cms__hcahps_archive` | release × hospital × measure | Union the three archived releases |
| intermediate | `int_hcahps_hrrp_period` | hospital | Pivot to wide format; survey-weight across periods |
| intermediate | `int_hrrp_by_hospital` | hospital | Pivot readmission ratios by condition; composite score |
| marts | `mart_hospital_benchmark` | hospital | Join everything; analysis-sample flag; quartiles; peer percentiles |

### Design choices

- **Read everything as text, then cast explicitly.** Automatic type detection turned ZIP codes into integers and dropped leading zeros (`02903` → `2903`), and turned alphanumeric facility IDs into nulls. All columns are read as `VARCHAR` and converted with `try_cast`, so suppressed values such as "Not Available" become `NULL` instead of failing the load.
- **Pivot with Jinja, not copy-paste.** Survey measures are defined once in a dictionary and the SQL is generated in a loop, so adding a measure is a one-line change.
- **Reusable weighting macro.** `weighted_avg()` ignores periods where a measure is missing, so one empty period does not drag a hospital's average down.
- **Composite readmission score uses a simple mean across conditions.** Discharge counts are suppressed for about 30% of condition rows, so weighting by discharges would silently drop data.
- **Analysis sample:** hospitals with HCAHPS data in all three periods, at least 300 completed surveys in total, and readmission ratios for at least two conditions (2,528 of 5,435 hospitals).

### Data quality

`dbt build` runs every model together with its tests:

- primary keys are unique and not null at every layer, including composite keys such as hospital × measure × release;
- condition codes and quartiles only take expected values;
- every hospital in the mart exists in the hospital dimension (`relationships` test);
- sanity check: the mean excess readmission ratio is 1.002, matching its definition (national expected = 1.0).

---

## Limitations

- **Correlation, not causation.** An r of −0.30 is a moderate association. Better-resourced hospitals may perform well on both measures.
- **Confounding.** Excess readmission ratios are risk-adjusted for clinical case mix, but not for social risk factors such as income or housing, which affect both patient experience and readmissions.
- **Survey-version change.** The 2025 HCAHPS redesign changed several measures, so the time-aligned analysis uses only measures from the pre-2025 survey.
- **Hospital-level analysis.** Findings describe hospitals, not individual patients.

---

## Repository structure

```
├── scripts/
│   ├── download.py                  # download current CMS files + manifest with download dates
│   ├── extract_hcahps_archive.py    # extract HCAHPS from archive zips and report their periods
│   └── export_for_tableau.py        # export dashboard tables from DuckDB to CSV
├── outreach/                        # dbt project
│   ├── models/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   └── macros/weighted_avg.sql
├── dashboards/overview.png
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

# 1. Current CMS files (writes data/raw/ and a manifest with download dates)
python scripts/download.py

# 2. Archived HCAHPS: download the April 2023, April 2024 and April 2025 hospital
#    archives from https://data.cms.gov/provider-data/archived-data/hospitals
#    into data/raw/archive_zips/, then:
python scripts/extract_hcahps_archive.py

# 3. Build all models and run all tests
cd outreach && dbt build && cd ..

# 4. Export the dashboard tables
python scripts/export_for_tableau.py
```

---

## Data governance

The project uses only public, hospital-level data and does not process protected health information (PHI).