SELECT
    customer_id,

    {{ standardize_columns_by_type({
        'customer_name': 'upper',
        'country': 'lower'
    }) }},

    signup_date

FROM {{ source('raw', 'raw_customers') }}