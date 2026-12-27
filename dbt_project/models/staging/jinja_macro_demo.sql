SELECT
    customer_id,
    {{ clean_string('customer_name') }} AS customer_name
FROM {{ source('raw', 'raw_customers') }}
