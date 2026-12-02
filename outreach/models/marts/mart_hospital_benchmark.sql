-- One row per hospital: profile + patient experience (Jul 2021 - Jun 2024)
-- + readmissions (same period) + county social-risk indicators.
-- in_analysis_sample = reliable HCAHPS (3 periods, 300+ surveys) and at least 2 HRRP conditions reported.

with info as (
    select * from {{ ref('stg_cms__hospital_info') }}
),

hcahps as (
    select * from {{ ref('int_hcahps_hrrp_period') }}
),

readm as (
    select * from {{ ref('int_hrrp_by_hospital') }}
),

sdoh as (
    select * from {{ ref('int_hospital_county_sdoh') }}
),

joined as (
    select
        info.facility_id,
        info.facility_name,
        info.state,
        info.county,
        info.hospital_type,
        info.hospital_ownership,
        info.overall_star_rating,
        hcahps.total_completed_surveys,
        hcahps.nurse_comm_topbox,
        hcahps.doctor_comm_topbox,
        hcahps.staff_responsive_topbox,
        hcahps.medicine_comm_topbox,
        hcahps.discharge_info_topbox,
        hcahps.care_transition_topbox,
        hcahps.cleanliness_topbox,
        hcahps.quietness_topbox,
        hcahps.overall_rating_9_10,
        hcahps.would_recommend_topbox,
        readm.n_conditions_reported,
        readm.avg_excess_readmission_ratio,
        readm.n_conditions_worse_than_expected,
        readm.err_ami,
        readm.err_cabg,
        readm.err_copd,
        readm.err_hf,
        readm.err_hip_knee,
        readm.err_pn,
        sdoh.county_fips,
        sdoh.sdoh_match_level,
        sdoh.food_insecurity_pct,
        sdoh.housing_insecurity_pct,
        sdoh.lack_transport_pct,
        sdoh.loneliness_pct,
        sdoh.snap_receipt_pct,
        sdoh.uninsured_pct,
        sdoh.disability_pct,
        sdoh.diabetes_pct,
        sdoh.copd_pct,
        coalesce(hcahps.is_reliable, false)
            and coalesce(readm.n_conditions_reported, 0) >= 2  as in_analysis_sample
    from info
    left join hcahps using (facility_id)
    left join readm  using (facility_id)
    left join sdoh   using (facility_id)
)

select
    *,
    -- quartiles computed only inside the analysis sample (1 = lowest experience)
    case when in_analysis_sample then
        ntile(4) over (partition by in_analysis_sample order by care_transition_topbox)
    end as care_transition_quartile,
    case when in_analysis_sample then
        ntile(4) over (partition by in_analysis_sample order by discharge_info_topbox)
    end as discharge_info_quartile,
    -- peer percentile of readmissions within the same state and hospital type (1 = worst)
    case when avg_excess_readmission_ratio is not null then
        round(percent_rank() over (
            partition by state, hospital_type, avg_excess_readmission_ratio is not null
            order by avg_excess_readmission_ratio), 3)
    end as readmission_peer_percentile
from joined