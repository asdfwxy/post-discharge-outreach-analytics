-- One row per hospital with county social-risk indicators.
-- County match, in order of priority:
--   1. manual override (seeds/county_name_overrides.csv)
--   2. state + normalized county name
--   3. Virginia-style 'X CITY' matched to 'X' when CDC omits the suffix
-- Otherwise falls back to the population-weighted state average (e.g. Connecticut,
-- whose CDC data use planning regions instead of counties).

{% set sdoh = ['food_insecurity_pct', 'housing_insecurity_pct', 'lack_transport_pct',
               'loneliness_pct', 'snap_receipt_pct', 'uninsured_pct',
               'disability_pct', 'diabetes_pct', 'copd_pct'] %}

with hospitals as (
    select
        h.facility_id,
        h.state,
        h.county,
        {{ county_key('h.county') }}  as county_key,
        o.county_fips                 as override_fips
    from {{ ref('stg_cms__hospital_info') }} h
    left join {{ ref('county_name_overrides') }} o
        on h.state = o.state and h.county = o.cms_county
),

places as (
    select * from {{ ref('stg_cdc__places_county') }}
),

matched as (
    select
        h.facility_id,
        h.state,
        h.county,
        coalesce(p_override.county_fips, p_exact.county_fips, p_city.county_fips) as county_fips
    from hospitals h
    left join places p_override
        on h.override_fips = p_override.county_fips
    left join places p_exact
        on h.state = p_exact.state and h.county_key = p_exact.county_key
    left join places p_city
        on h.state = p_city.state
       and h.county_key like '%CITY'
       and regexp_replace(h.county_key, 'CITY$', '') = p_city.county_key
),

state_avg as (
    select
        state,
        {% for c in sdoh %}
        {{ weighted_avg(c, 'population') }} as {{ c }}{{ "," if not loop.last }}
        {% endfor %}
    from places
    group by state
)

select
    m.facility_id,
    m.county                                        as hospital_county,
    m.county_fips,
    case
        when m.county_fips is not null then 'county'
        when s.state is not null       then 'state'
        else 'none'
    end                                             as sdoh_match_level,
    {% for c in sdoh %}
    round(coalesce(p.{{ c }}, s.{{ c }}), 2)        as {{ c }}{{ "," if not loop.last }}
    {% endfor %}
from matched m
left join places    p on m.county_fips = p.county_fips
left join state_avg s on m.state = s.state