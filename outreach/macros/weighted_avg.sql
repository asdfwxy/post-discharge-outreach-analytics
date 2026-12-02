{% macro weighted_avg(value_col, weight_col) %}
    sum({{ value_col }} * {{ weight_col }})
        / nullif(sum(case when {{ value_col }} is not null then {{ weight_col }} end), 0)
{% endmacro %}
