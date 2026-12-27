SELECT
    subscription_id,
    customer_id,
    plan_name,
    monthly_price,

    CASE
        WHEN monthly_price >= {{ var('premium_price_threshold') }}
            THEN 'Premium'
        ELSE 'Standard'
    END AS price_category

FROM {{ ref('stg_subscriptions') }}
