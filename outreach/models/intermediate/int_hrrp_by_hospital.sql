-- One row per hospital: excess readmission ratios (ERR) across HRRP conditions.
-- ERR > 1 means more readmissions than expected for that hospital's case mix.
-- Composite uses a simple mean, because discharge counts are suppressed for ~30% of rows.

{% set conditions = ['AMI', 'CABG', 'COPD', 'HF', 'HIP-KNEE', 'PN'] %}

with hrrp as (
    select * from {{ ref('stg_cms__hrrp') }}
)

select
    facility_id,
    count(excess_readmission_ratio)                    as n_conditions_reported,
    round(avg(excess_readmission_ratio), 4)            as avg_excess_readmission_ratio,
    count_if(excess_readmission_ratio > 1)             as n_conditions_worse_than_expected,
    {% for c in conditions %}
    max(case when condition = '{{ c }}' then excess_readmission_ratio end)
                                                       as err_{{ c | lower | replace('-', '_') }},
    {% endfor %}
    min(period_start)                                  as hrrp_period_start,
    max(period_end)                                    as hrrp_period_end
from hrrp
group by facility_id
