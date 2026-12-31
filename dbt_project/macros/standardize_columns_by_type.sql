{% macro standardize_columns_by_type(column_config) %}

    {% for column, case_type in column_config.items() %}

        {{ standardize_text(column, case_type) }}
        AS {{ column }}

        {% if not loop.last %},{% endif %}

    {% endfor %}

{% endmacro %}