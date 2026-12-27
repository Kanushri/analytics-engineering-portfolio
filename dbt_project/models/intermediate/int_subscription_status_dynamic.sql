SELECT
    subscription_id,
    customer_id,
    plan_name,
    status,

    {{ generate_status_case('status') }} AS status_label

FROM {{ ref('stg_subscriptions') }}
