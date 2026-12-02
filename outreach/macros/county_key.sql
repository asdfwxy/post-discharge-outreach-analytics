{#- Normalize a county name into a join key:
    'St. Louis' / 'SAINT LOUIS' -> STLOUIS, 'DeKalb' / 'DE KALB' -> DEKALB,
    trailing County / Parish / Borough / Census Area removed, '... city' kept (Virginia). -#}
{% macro county_key(col) %}
    regexp_replace(
        regexp_replace(
            replace(upper(trim({{ col }})), 'SAINT', 'ST'),
            ' (COUNTY|PARISH|BOROUGH|CENSUS AREA|MUNICIPALITY)$', ''),
        '[^A-Z]', '', 'g')
{% endmacro %}
