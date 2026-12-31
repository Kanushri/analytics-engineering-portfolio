{% macro date_diff_days(start_date, end_date) %}

    {{ return(
        adapter.dispatch(
            'date_diff_days',
            'analytics_engineering_portfolio'
        )(start_date, end_date)
    ) }}

{% endmacro %}


{% macro postgres__date_diff_days(start_date, end_date) %}

    ({{ end_date }}::date - {{ start_date }}::date)

{% endmacro %}


{% macro default__date_diff_days(start_date, end_date) %}

    {{ exceptions.raise_compiler_error(
        'date_diff_days is not implemented for this database adapter.'
    ) }}

{% endmacro %}