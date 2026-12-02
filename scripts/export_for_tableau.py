"""Export dashboard-ready tables from the DuckDB warehouse to CSV for Tableau Public."""
import pathlib

import duckdb

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "data" / "exports"

CORRELATIONS_SQL = """
unpivot (
    select
      corr(nurse_comm_topbox, avg_excess_readmission_ratio)       as "Nurse communication",
      corr(doctor_comm_topbox, avg_excess_readmission_ratio)      as "Doctor communication",
      corr(staff_responsive_topbox, avg_excess_readmission_ratio) as "Staff responsiveness",
      corr(medicine_comm_topbox, avg_excess_readmission_ratio)    as "Communication about medicines",
      corr(discharge_info_topbox, avg_excess_readmission_ratio)   as "Discharge information",
      corr(care_transition_topbox, avg_excess_readmission_ratio)  as "Care transition",
      corr(cleanliness_topbox, avg_excess_readmission_ratio)      as "Cleanliness",
      corr(quietness_topbox, avg_excess_readmission_ratio)        as "Quietness",
      corr(overall_rating_9_10, avg_excess_readmission_ratio)     as "Overall rating (9-10)",
      corr(would_recommend_topbox, avg_excess_readmission_ratio)  as "Would recommend"
    from mart_hospital_benchmark
    where in_analysis_sample
) on columns(*) into name dimension value correlation
"""


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(str(ROOT / "data" / "warehouse.duckdb"), read_only=True)
    exports = {
        "mart_hospital_benchmark": "select * from mart_hospital_benchmark",
        "hcahps_readmission_correlations": CORRELATIONS_SQL,
    }
    for name, sql in exports.items():
        path = OUT / f"{name}.csv"
        con.execute(f"copy ({sql}) to '{path}' (header, delimiter ',')")
        rows = con.execute(f"select count(*) from read_csv('{path}')").fetchall()[0][0]
        print(f"{path.name:45s} {rows:>6,} rows")


if __name__ == "__main__":
    main()
