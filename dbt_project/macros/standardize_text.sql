
{% macro standardize_text(column_name, case_type='upper') %}

    {% if case_type == 'upper' %}
        UPPER(TRIM({{ column_name }}))

    {% elif case_type == 'lower' %}
        LOWER(TRIM({{ column_name }}))

    {% else %}
        TRIM({{ column_name }})
    {% endif %}

{% endmacro %}
