SELECT
    customer_id,
    customer_name,
    country,
    signup_date,

    {{ date_diff_days(
        'signup_date',
        'CURRENT_DATE'
    ) }} AS days_since_signup

FROM {{ source('raw', 'raw_customers') }}