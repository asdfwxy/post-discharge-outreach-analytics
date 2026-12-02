with source as (
    select * from {{ source('cms', 'hcahps_archive') }}
)

select
    strptime(regexp_extract(filename, 'hospitals_(\d{4}-\d{2}-\d{2})', 1), '%Y-%m-%d')::date
                                                               as release_date,
    lpad(trim("Facility ID"), 6, '0')                          as facility_id,
    trim("HCAHPS Measure ID")                                  as measure_id,
    try_cast("HCAHPS Answer Percent" as integer)               as answer_percent,
    try_cast("HCAHPS Linear Mean Value" as integer)            as linear_mean_value,
    try_cast("Patient Survey Star Rating" as integer)          as star_rating,
    try_cast("Number of Completed Surveys" as integer)         as completed_surveys,
    coalesce(try_cast("Start Date" as date),
             try_strptime("Start Date", '%m/%d/%Y')::date)     as period_start,
    coalesce(try_cast("End Date" as date),
             try_strptime("End Date", '%m/%d/%Y')::date)       as period_end
from source
