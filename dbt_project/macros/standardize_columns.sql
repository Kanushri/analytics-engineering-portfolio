{% macro standardize_columns(columns, case_type='upper') %}

    {% for column in columns %}

        {{ standardize_text(column, case_type) }}
        AS {{ column }}

        {% if not loop.last %},{% endif %}

    {% endfor %}

{% endmacro %}