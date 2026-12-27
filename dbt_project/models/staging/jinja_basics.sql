
{% set country = 'India' %}
{% set tax_rate = 0.18 %}

SELECT
    '{{ country }}' AS country_name,
    {{ tax_rate }} AS tax_rate,
    1000 AS base_amount,
    1000 * (1 + {{ tax_rate }}) AS amount_with_tax
