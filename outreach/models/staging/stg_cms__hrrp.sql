with source as (
    select * from {{ source('cms', 'hrrp_hospital') }}
)

select
    lpad(trim("Facility ID"), 6, '0')                              as facility_id,
    trim("Measure Name")                                           as measure_name,
    regexp_extract(trim("Measure Name"), 'READM-30-(.*)-HRRP', 1)  as condition,
    try_cast("Number of Discharges" as integer)                    as num_discharges,
    try_cast("Excess Readmission Ratio" as double)                 as excess_readmission_ratio,
    try_cast("Predicted Readmission Rate" as double)               as predicted_readmission_rate,
    try_cast("Expected Readmission Rate" as double)                as expected_readmission_rate,
    try_cast("Number of Readmissions" as integer)                  as num_readmissions,
    trim("Number of Readmissions") = 'Too Few to Report'           as is_too_few_to_report,
    coalesce(try_cast("Start Date" as date),
             try_strptime("Start Date", '%m/%d/%Y')::date)         as period_start,
    coalesce(try_cast("End Date" as date),
             try_strptime("End Date", '%m/%d/%Y')::date)           as period_end
from source
