SELECT
    customer_id,

    {{ standardize_text('customer_name') }} AS customer_name,

    {{ standardize_text('email', 'lower') }} AS email,

    {{ standardize_text('country', 'upper') }} AS country

FROM {{ source('raw', 'raw_customers') }}
