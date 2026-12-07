SELECT
    country_code,
    country_name,
    region
FROM {{ ref('country_codes') }}