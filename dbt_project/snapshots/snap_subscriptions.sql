{% snapshot snap_subscriptions %}

{{
    config(
        target_schema='snapshots',
        unique_key='subscription_id',
        strategy='check',
        check_cols=['plan_name', 'monthly_price', 'status']
    )
}}

SELECT
    subscription_id,
    customer_id,
    plan_name,
    monthly_price,
    start_date,
    end_date,
    status
FROM {{ source('raw', 'raw_subscriptions') }}

{% endsnapshot %}