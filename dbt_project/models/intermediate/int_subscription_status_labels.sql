SELECT
    subscription_id,
    customer_id,
    plan_name,
    status,

    {{ map_subscription_status('status') }} AS status_label

FROM {{ ref('stg_subscriptions') }}
