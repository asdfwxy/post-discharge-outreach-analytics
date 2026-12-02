-- One row per hospital: HCAHPS top-box %, survey-weighted across the three
-- releases that together cover the HRRP period (Jul 2021 - Jun 2024).
-- Only measures that exist in the pre-2025 survey version are used.

{% set topbox_measures = {
    'H_COMP_1_A_P':      'nurse_comm_topbox',
    'H_COMP_2_A_P':      'doctor_comm_topbox',
    'H_COMP_3_A_P':      'staff_responsive_topbox',
    'H_COMP_5_A_P':      'medicine_comm_topbox',
    'H_COMP_6_Y_P':      'discharge_info_topbox',
    'H_COMP_7_SA':       'care_transition_topbox',
    'H_CLEAN_HSP_A_P':   'cleanliness_topbox',
    'H_QUIET_HSP_A_P':   'quietness_topbox',
    'H_HSP_RATING_9_10': 'overall_rating_9_10',
    'H_RECMND_DY':       'would_recommend_topbox'
} %}

with hcahps as (
    select * from {{ ref('stg_cms__hcahps_archive') }}
),

per_period as (
    select
        facility_id,
        release_date,
        min(period_start)      as period_start,
        max(period_end)        as period_end,
        max(completed_surveys) as completed_surveys,
        {% for measure_id, col in topbox_measures.items() %}
        max(case when measure_id = '{{ measure_id }}' then answer_percent end) as {{ col }}{{ "," if not loop.last }}
        {% endfor %}
    from hcahps
    group by facility_id, release_date
)

select
    facility_id,
    count(*)                          as n_periods,
    min(period_start)                 as hcahps_period_start,
    max(period_end)                   as hcahps_period_end,
    sum(completed_surveys)            as total_completed_surveys,
    {% for measure_id, col in topbox_measures.items() %}
    round({{ weighted_avg(col, 'completed_surveys') }}, 1) as {{ col }},
    {% endfor %}
    -- reliable = present in all three periods with 300+ surveys in total
    count(*) = 3 and coalesce(sum(completed_surveys), 0) >= 300 as is_reliable
from per_period
group by facility_id

