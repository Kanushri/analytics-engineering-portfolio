{% macro generate_status_case(column_name) %}

    {% set status_query %}
        SELECT DISTINCT status
        FROM {{ ref('stg_subscriptions') }}
        WHERE status IS NOT NULL
        ORDER BY status
    {% endset %}

    {% set status_results = run_query(status_query) %}

    CASE
        {% if execute and status_results is not none %}
            {% for row in status_results %}
                WHEN {{ column_name }} = '{{ row[0] }}'
                    THEN '{{ row[0] | title }}'
            {% endfor %}
        {% endif %}
        ELSE 'Unknown'
    END

{% endmacro %}
