"""Does the patient-experience / readmission association survive controls?

Outcome: excess readmission ratio expressed as % above expected ((ERR - 1) * 100).
Predictor: care-transition (or discharge-information) top-box, standardized (1 SD).
Within each sample, models add controls step by step on the SAME hospitals:
  1. experience only  2. + county social risk  3. + hospital characteristics
Robust (HC3) standard errors.

Samples (CDC's social-needs measures come from an optional survey module that
11 states did not field, so coverage differs by measure):
  main         - all 9 county measures (smallest sample)
  robustness_a - 4 measures available in more states
  robustness_b - no county measures (full analysis sample)
"""
import pathlib

import duckdb
import numpy as np
import pandas as pd
import statsmodels.formula.api as smf

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOCIAL_NEEDS = ["food_insecurity_pct", "housing_insecurity_pct", "lack_transport_pct",
                "loneliness_pct", "snap_receipt_pct"]
BROAD = ["uninsured_pct", "disability_pct", "diabetes_pct", "copd_pct"]
SAMPLES = {
    "main (9 county measures)": SOCIAL_NEEDS + BROAD,
    "robustness A (4 broad county measures)": BROAD,
    "robustness B (no county measures)": [],
}
PREDICTORS = {"care_transition_topbox": "Care transition",
              "discharge_info_topbox": "Discharge information"}
HOSPITAL_TERMS = "C(hospital_type) + C(hospital_ownership) + log_surveys_z"


def zscore(s):
    return (s - s.mean()) / s.std()


def fit_row(df, formula, x, sample, label, model):
    fit = smf.ols(formula, data=df).fit(cov_type="HC3")
    lo, hi = fit.conf_int().loc[x]
    return {"sample": sample, "predictor": label, "model": model, "n": int(fit.nobs),
            "coef_per_1sd": fit.params[x], "ci_low": lo, "ci_high": hi,
            "p_value": fit.pvalues[x], "r_squared": fit.rsquared}


def main():
    con = duckdb.connect(str(ROOT / "data" / "warehouse.duckdb"), read_only=True)
    base = con.execute("select * from mart_hospital_benchmark where in_analysis_sample").df()
    base["err_pct"] = (base["avg_excess_readmission_ratio"] - 1) * 100

    rows = []
    for sample, county_cols in SAMPLES.items():
        needed = ["err_pct", "hospital_type", "hospital_ownership",
                  "total_completed_surveys", *PREDICTORS, *county_cols]
        df = base.dropna(subset=needed).copy()
        # standardize within the sample so "1 SD" means the same thing for every model in it
        df["log_surveys_z"] = zscore(np.log(df["total_completed_surveys"]))
        for c in [*PREDICTORS, *county_cols]:
            df[f"{c}_z"] = zscore(df[c])
        county_terms = " + ".join(f"{c}_z" for c in county_cols)

        for pred, label in PREDICTORS.items():
            x = f"{pred}_z"
            specs = {"1. Experience only": f"err_pct ~ {x}"}
            if county_cols:
                specs["2. + County social risk"] = f"err_pct ~ {x} + {county_terms}"
                specs["3. + Hospital characteristics"] = f"err_pct ~ {x} + {county_terms} + {HOSPITAL_TERMS}"
            else:
                specs["3. + Hospital characteristics"] = f"err_pct ~ {x} + {HOSPITAL_TERMS}"
            for model, formula in specs.items():
                rows.append(fit_row(df, formula, x, sample, label, model))

    results = pd.DataFrame(rows)
    out = ROOT / "data" / "exports" / "regression_results.csv"
    out.parent.mkdir(parents=True, exist_ok=True)
    results.to_csv(out, index=False)

    pd.set_option("display.width", 160)
    for sample, grp in results.groupby("sample", sort=False):
        print(f"\n=== {sample} ===")
        print(grp.drop(columns="sample").round({"coef_per_1sd": 3, "ci_low": 3, "ci_high": 3,
                                                "p_value": 4, "r_squared": 3}).to_string(index=False))
    print(f"\nSaved to {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()