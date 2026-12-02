# Post-Discharge Outreach Analytics Platform

**Which hospitals need post-discharge outreach most, which patients should get the call, and is it worth it?**

An end-to-end analytics project on public CMS data that looks at the problem from the side of a patient-engagement vendor. It links patient-experience surveys to Medicare readmission penalties for more than 2,500 U.S. hospitals over the **same measurement period**, builds a tested dbt + DuckDB pipeline, and turns the result into a prioritized list of hospitals where better discharge communication is most likely to pay off.

> Status: Week 1 of 4 complete (hospital-level pipeline and first findings). See [Roadmap](#roadmap).

---

## Key findings (so far)

Across **2,528 hospitals** with reliable survey and readmission data (July 2021 – June 2024):

**1. Hospitals with better care transitions have fewer excess readmissions, in a steady gradient.**

| Care-transition quartile | Hospitals | Top-box range (%) | Avg. excess readmission ratio | Avg. conditions with excess readmissions |
|---|---|---|---|---|
| 1 (lowest) | 632 | 26.8 – 45.3 | 1.018 | 2.53 |
| 2 | 632 | 45.3 – 48.7 | 1.002 | 2.19 |
| 3 | 632 | 48.7 – 52.0 | 0.999 | 2.08 |
| 4 (highest) | 632 | 52.0 – 90.1 | 0.989 | 1.80 |

Bottom-quartile hospitals had excess readmissions in **2.53** of the six HRRP conditions on average, versus **1.80** in the top quartile (about 29% fewer).

**2. Discharge-related communication matters most; the hospital environment matters least.**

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

The dimensions most strongly linked to readmissions are about whether patients leave the hospital prepared, which is exactly what post-discharge outreach targets. Environment measures (cleanliness, quietness) show the weakest link.

These are associations, not causal effects. See [Limitations](#limitations).

---

## Business questions

1. **Hospital level:** Which hospitals combine high excess readmissions with weak discharge communication, making them the strongest candidates for outreach?
2. **Patient level:** Within a hospital, which discharged patients are at highest risk of a 30-day readmission and should be contacted first?
3. **Value:** How many readmissions and dollars could a targeted outreach program avoid, and how should a hospital test it?

Week 1 answers the first question descriptively. Questions 2 and 3 are on the roadmap.

---

## Data

All data are public. No real patient-level data are used.

| Source | Content | Measurement period | Rows | Grain |
|---|---|---|---|---|
| [CMS HCAHPS – Hospital](https://data.cms.gov/provider-data/dataset/dgck-syfz) (current) | Patient-experience survey | Jan 2025 – Dec 2025 | 512,209 | hospital × survey answer |
| [CMS HCAHPS archive](https://data.cms.gov/provider-data/archived-data/hospitals) (3 releases) | Patient-experience survey | Jul 2021 – Jun 2024 | 1,340,688 | release × hospital × survey answer |
| [CMS Hospital Readmissions Reduction Program](https://data.cms.gov/provider-data/dataset/9n3s-kdb3) | Excess readmission ratio by condition | Jul 2021 – Jun 2024 | 18,330 | hospital × condition |
| [CMS Hospital General Information](https://data.cms.gov/provider-data/) | Type, ownership, location, star rating | Current | 5,435 | hospital |
| [CDC PLACES County Data](https://data.cdc.gov/d/i46a-9kgh) | Health and social-need indicators | 2025 release | 3,143 | county |

### Aligning the measurement periods

The current HCAHPS file covers calendar 2025, while the readmission data cover July 2021 – June 2024. Comparing them directly would relate *later* patient experience to *earlier* readmissions.

To fix this, the project uses three archived HCAHPS releases whose measurement periods tile the readmission window exactly:

| Archive release | HCAHPS period |
|---|---|
| April 2023 | Jul 2021 – Jun 2022 |
| April 2024 | Jul 2022 – Jun 2023 |
| April 2025 | Jul 2023 – Jun 2024 |

Each hospital's scores are averaged across the three periods, weighted by the number of completed surveys. A side benefit: the older survey version still includes the **Care Transition** measure, which asks whether patients understood how to manage their care after discharge. It was dropped in the 2025 redesign.

The 2025 data are kept separately as the *current* hospital profile for the dashboard.

---

## Approach

```
CMS / CDC CSVs ──► DuckDB ──► dbt: staging ──► intermediate ──► marts ──► analysis & dashboard
                              (clean, type)   (pivot, roll up)  (one row per hospital)
```

**Stack:** Python, DuckDB, dbt-core with dbt-duckdb, Git/GitHub. Planned: Tableau, scikit-learn, GitHub Actions.

### dbt models

| Layer | Model | Grain | What it does |
|---|---|---|---|
| staging | `stg_cms__hospital_info` | hospital | Clean hospital attributes |
| staging | `stg_cms__hrrp` | hospital × condition | Cast ratios and dates; extract condition code |
| staging | `stg_cms__hcahps` | hospital × measure | Clean 2025 survey (long format) |
| staging | `stg_cms__hcahps_archive` | release × hospital × measure | Union the three archived releases |
| intermediate | `int_hcahps_hrrp_period` | hospital | Pivot to wide format and survey-weight across periods |
| intermediate | `int_hrrp_by_hospital` | hospital | Pivot readmission ratios by condition; composite score |
| marts | `mart_hospital_benchmark` | hospital | Join everything; analysis-sample flag; quartiles; peer percentiles |

### Design choices

- **Read everything as text, then cast explicitly.** Auto type detection turned ZIP codes into integers and dropped leading zeros (e.g. `02903` → `2903`). All columns are read as `VARCHAR` and converted with `try_cast`, so suppressed values such as "Not Available" become `NULL` instead of failing the load.
- **Pivot with Jinja, not copy-paste.** Survey measures are defined once in a dictionary and the SQL is generated in a loop. Adding a measure is a one-line change.
- **Reusable weighting macro.** `weighted_avg()` ignores periods where a measure is missing, so one empty period does not drag a hospital's average down.
- **Composite readmission score uses a simple mean across conditions.** Discharge counts are suppressed for about 30% of condition rows, so weighting by discharges would silently drop data.
- **Analysis sample:** hospitals with HCAHPS data in all three periods, at least 300 completed surveys in total, and readmission ratios for at least two conditions (2,528 of 5,435 hospitals).

### Data quality

Every model is covered by dbt tests (`dbt build` runs models and tests together):

- primary keys are unique and not null at every layer, including composite keys such as hospital × measure × release;
- condition codes and quartiles only take expected values;
- every hospital in the mart exists in the hospital dimension (`relationships`);
- sanity checks during development: the mean excess readmission ratio is 1.002, matching its definition (national expected = 1.0).

---

## Limitations

- **Correlation, not causation.** An r of −0.30 is a moderate association. Better-resourced hospitals may do well on both measures.
- **Not yet adjusted for confounders.** Excess readmission ratios are risk-adjusted for clinical case mix, but not for social risk factors. Week 2 adds county-level social determinants (CDC PLACES) and hospital characteristics in a regression.
- **Survey-version change.** The 2025 HCAHPS redesign changed several measures, so the time-aligned analysis uses only measures that exist in the pre-2025 survey.
- **Ecological level.** Findings describe hospitals, not individual patients.

---

## Repository structure

```
├── scripts/
│   ├── download.py                  # download current CMS / CDC files + manifest
│   └── extract_hcahps_archive.py    # extract HCAHPS from archive zips, report periods
├── outreach/                        # dbt project
│   ├── models/
│   │   ├── staging/
│   │   ├── intermediate/
│   │   └── marts/
│   ├── macros/weighted_avg.sql
│   └── tests/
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

# 1. Current CMS / CDC files (writes data/raw/ and a manifest with download dates)
python scripts/download.py

# 2. Archived HCAHPS: download the April 2023, April 2024 and April 2025 hospital
#    archives from https://data.cms.gov/provider-data/archived-data/hospitals
#    into data/raw/archive_zips/, then:
python scripts/extract_hcahps_archive.py

# 3. Build and test all models
cd outreach
dbt build
```

---

## Roadmap

- [x] **Week 1:** Pipeline, time-aligned HCAHPS, hospital benchmark mart, first findings
- [ ] **Week 2:** Social determinants (CDC PLACES), regression with controls, five-year trends, outreach priority score, CI with GitHub Actions
- [ ] **Week 3:** Patient-level 30-day readmission logic in SQL on synthetic EHR data (Synthea), calibrated risk model
- [ ] **Week 4:** Outreach ROI simulation and A/B test design, executive and staff Tableau dashboards, LLM-generated hospital briefs with automated fact-checking

---

## Data governance

This project uses only public, hospital-level data and synthetic patient records. It does not process protected health information (PHI). A note on how the same pipeline would handle real PHI (HIPAA Safe Harbor de-identification, minimum-necessary access, no PHI sent to third-party APIs without a BAA) will be added in Week 4.