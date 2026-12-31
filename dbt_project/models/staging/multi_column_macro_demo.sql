SELECT
    customer_id,

    {{ standardize_columns(
        ['customer_name', 'country'],
        'upper'
    ) }},

    signup_date

FROM {{ source('raw', 'raw_customers') }}