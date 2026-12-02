with source as (
    select * from {{ source('cms', 'hospital_general_info') }}
)

select
    lpad(trim("Facility ID"), 6, '0')                         as facility_id,
    trim("Facility Name")                                     as facility_name,
    trim("City/Town")                                         as city,
    upper(trim("State"))                                      as state,
    lpad(trim("ZIP Code"), 5, '0')                            as zip_code,
    upper(trim("County/Parish"))                              as county,
    trim("Hospital Type")                                     as hospital_type,
    trim("Hospital Ownership")                                as hospital_ownership,
    lower(trim("Emergency Services")) in ('yes', 'true')      as has_emergency_services,
    try_cast("Hospital overall rating" as integer)            as overall_star_rating,
    try_cast("Count of Facility READM Measures" as integer)   as readm_measure_count,
    try_cast("Count of READM Measures Better" as integer)     as readm_measures_better,
    try_cast("Count of READM Measures Worse" as integer)      as readm_measures_worse,
    try_cast("Count of Facility Pt Exp Measures" as integer)  as pt_exp_measure_count
from source
