with source as (
    select * from {{ source('cms', 'hcahps_hospital') }}
)

select
    lpad(trim("Facility ID"), 6, '0')                          as facility_id,
    trim("HCAHPS Measure ID")                                  as measure_id,
    trim("HCAHPS Question")                                    as question,
    trim("HCAHPS Answer Description")                          as answer_description,
    try_cast("Patient Survey Star Rating" as integer)          as star_rating,
    try_cast("HCAHPS Answer Percent" as integer)               as answer_percent,
    try_cast("HCAHPS Linear Mean Value" as integer)            as linear_mean_value,
    try_cast("Number of Completed Surveys" as integer)         as completed_surveys,
    try_cast("Survey Response Rate Percent" as integer)        as response_rate_pct,
    coalesce(try_cast("Start Date" as date),
             try_strptime("Start Date", '%m/%d/%Y')::date)     as period_start,
    coalesce(try_cast("End Date" as date),
             try_strptime("End Date", '%m/%d/%Y')::date)       as period_end
from source
