{% set measures = {
    'FOODINSECU': 'food_insecurity_pct',
    'HOUSINSECU': 'housing_insecurity_pct',
    'LACKTRPT':   'lack_transport_pct',
    'LONELINESS': 'loneliness_pct',
    'FOODSTAMP':  'snap_receipt_pct',
    'ACCESS2':    'uninsured_pct',
    'DISABILITY': 'disability_pct',
    'DIABETES':   'diabetes_pct',
    'COPD':       'copd_pct'
} %}

with source as (
    select * from {{ source('cdc', 'cdc_places_county') }}
),

base as (
    select
        upper(trim(StateAbbr))                      as state,
        trim(CountyName)                            as county_name,
        lpad(trim(CountyFIPS), 5, '0')              as county_fips,
        {{ county_key('CountyName') }}              as base_key,
        try_cast(TotalPopulation as integer)        as population,
        {% for code, col in measures.items() %}
        try_cast({{ code }}_CrudePrev as double)    as {{ col }}{{ "," if not loop.last }}
        {% endfor %}
    from source
)

select
    * exclude (base_key),
    -- Independent cities (FIPS county code >= 510) that share a name with a county
    -- in the same state (e.g. Baltimore city vs. Baltimore County) get a CITY suffix,
    -- matching how CMS writes them ('BALTIMORE CITY').
    case
        when count(*) over (partition by state, base_key) > 1
             and try_cast(substr(county_fips, 3, 3) as integer) >= 510
        then base_key || 'CITY'
        else base_key
    end                                             as county_key
from base