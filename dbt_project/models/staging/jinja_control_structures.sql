{% set revenue = 7500 %}
{% set statuses = ['completed', 'pending', 'failed'] %}

SELECT
    {{ revenue }} AS monthly_revenue,

    {% if revenue >= 10000 %}
        'High'
    {% elif revenue >= 5000 %}
        'Medium'
    {% else %}
        'Low'
    {% endif %} AS revenue_category,

    {% for status in statuses %}
        '{{ status }}'
        {% if not loop.last %},{% endif %}
    {% endfor %}
    AS payment_statuses
