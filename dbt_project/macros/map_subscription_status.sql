{% macro map_subscription_status(column_name) %}

    {% set status_mapping = {
        'active': 'Active Subscription',
        'cancelled': 'Cancelled Subscription'
    } %}

    CASE
        {% for source_status, label in status_mapping.items() %}
            WHEN {{ column_name }} = '{{ source_status }}'
                THEN '{{ label }}'
        {% endfor %}
        ELSE 'Unknown'
    END

{% endmacro %}
