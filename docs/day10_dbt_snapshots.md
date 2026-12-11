# Day 10 – dbt Snapshots and Slowly Changing Dimensions (SCD Type 2)

## 1. Learning Objectives

By the end of this exercise, we should understand:

- The difference between Slowly Changing Dimension (SCD) Type 1 and Type 2.
- Why historical tracking is important in analytics engineering.
- How dbt snapshots capture changes in source records.
- How to configure a snapshot using the `check` strategy.
- How `unique_key` and `check_cols` work.
- How dbt manages historical versions using `dbt_valid_from` and `dbt_valid_to`.
- How to query current and historical records.

## 2. What Are Slowly Changing Dimensions?

Slowly Changing Dimensions (SCDs) are techniques used in data warehousing to manage changes in dimension attributes over time.

For example, imagine a customer subscription that initially has:

| Subscription ID | Plan | Monthly Price | Status |
|---|---|---:|---|
| 102 | Pro | 2000 | Active |

Later, the customer upgrades to Enterprise:

| Subscription ID | Plan | Monthly Price | Status |
|---|---|---:|---|
| 102 | Enterprise | 3000 | Active |

If the source system overwrites the previous values, the original Pro subscription information is no longer available in that source table.

This creates a problem when we want to answer historical questions, such as:

- What plan was the customer subscribed to last month?
- When did the customer upgrade?
- What was the subscription price before the upgrade?

SCD techniques help manage these changes.

### 2.1 SCD Type 1 – Overwrite

SCD Type 1 overwrites the previous value with the latest value.

Example:

| Subscription ID | Plan | Monthly Price |
|---|---|---:|
| 102 | Enterprise | 3000 |

The previous Pro version is lost from the table.

Use cases:
- Correcting inaccurate data.
- Updating attributes where historical values are not required.

### 2.2 SCD Type 2 – Preserve History

SCD Type 2 preserves the previous version and creates a new record whenever a tracked attribute changes.

Example:

| Subscription ID | Plan | Monthly Price | Valid From | Valid To |
|---|---|---:|---|---|
| 102 | Pro | 2000 | 13:00 | 13:15 |
| 102 | Enterprise | 3000 | 13:15 | NULL |

The previous record remains available, and the new record represents the current state.

Use cases:
- Subscription plan history.
- Customer address changes.
- Product category changes.
- Historical customer segmentation.
- Tracking changes in business attributes over time.

## 3. What Are dbt Snapshots?

dbt snapshots provide a way to implement SCD Type 2 on source tables that may overwrite existing records.

A snapshot compares the source data with previously captured records and identifies changes based on the configured strategy.

When a tracked change is detected, dbt:
1. Closes the validity period of the previous version.
2. Inserts a new version of the record.
3. Maintains metadata that allows us to query historical and current states.

Unlike a regular dbt model, a snapshot maintains historical versions across executions.

## 4. Understanding Snapshot Strategies

dbt provides two common snapshot strategies:

### Timestamp Strategy

Uses a source column such as `updated_at` to identify changes.

Configuration:

`strategy='timestamp'`

It requires a reliable timestamp column that is updated whenever the source record changes.

### Check Strategy

Compares selected columns between snapshot executions.

Configuration:

`strategy='check'`

It uses `check_cols` to define which columns should be monitored.

For this exercise, our source table did not expose an `updated_at` column, so we selected the check strategy.

## 5. Source Table and Existing Data

Our source table was:

- Schema: `public`
- Table: `raw_subscriptions`

The staging model `stg_subscriptions.sql` exposed these columns:

- `subscription_id`
- `customer_id`
- `plan_name`
- `monthly_price`
- `start_date`
- `end_date`
- `status`

The initial source data contained four subscription records:

| Subscription ID | Customer ID | Plan | Monthly Price | Status |
|---|---:|---|---:|---|
| 101 | 1 | Starter | 1000 | Cancelled |
| 102 | 1 | Pro | 2000 | Active |
| 103 | 2 | Pro | 2000 | Active |
| 104 | 3 | Starter | 1000 | Active |

## 6. Creating the dbt Snapshot

### 6.1 Snapshot File Location

We created the snapshot inside the dbt snapshots directory:

`dbt_project/snapshots/snap_subscriptions.sql`

If the directory does not exist, create it:

```bash
mkdir -p dbt_project/snapshots
```

### 6.2 Snapshot SQL Configuration

The complete snapshot implementation:

```sql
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
```

### 6.3 Understanding Each Configuration Parameter

| Parameter | Value | Purpose |
|---|---|---|
| `target_schema` | `snapshots` | Stores the snapshot table in the snapshots schema. |
| `unique_key` | `subscription_id` | Identifies each subscription record uniquely. |
| `strategy` | `check` | Detects changes by comparing selected column values. |
| `check_cols` | `plan_name`, `monthly_price`, `status` | Specifies which attributes should trigger a new historical version. |

**Important distinction:**

The `unique_key` identifies the business entity being tracked. It does not define which attributes should trigger a new version.

The `check_cols` list defines the attributes that dbt monitors for changes.

For our exercise:

- Changing `plan_name` triggers a new version.
- Changing `monthly_price` triggers a new version.
- Changing `status` triggers a new version.
- Changing only an untracked attribute does not trigger a new version.

### 6.4 Why We Selected These Columns

We selected `plan_name`, `monthly_price`, and `status` because these represent meaningful subscription changes.

We retained `customer_id`, `start_date`, and `end_date` in the snapshot output, but did not include them in `check_cols`.

This is an intentional design decision for the learning exercise. In a production implementation, the tracked columns should reflect the complete set of business attributes whose historical changes matter.

## 7. Validating the Snapshot Configuration

Before executing the snapshot, we validated the dbt project.

Command:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main parse
```

Result:

- dbt Core version: 1.12.5
- PostgreSQL adapter: 1.11.0
- Parsing completed successfully.
- One snapshot was recognized.

The following runtime warning appeared:

```text
RuntimeWarning: 'dbt.cli.main' found in sys.modules
```

This warning did not prevent execution. dbt parsing completed successfully.

## 8. Executing the Initial Snapshot

Command:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main snapshot --select snap_subscriptions
```

Execution result:

```text
Found 7 models, 22 data tests, 1 seed, 1 snapshot, 3 sources, 477 macros

1 of 1 START snapshot snapshots.snap_subscriptions
1 of 1 OK snapshotted snapshots.snap_subscriptions [SELECT 4 in 0.06s]

Finished running 1 snapshot
Completed successfully

PASS=1 WARN=0 ERROR=0 SKIP=0 NO-OP=0 REUSED=0 TOTAL=1
```

### 8.1 What Happened During the First Run?

The initial snapshot captured all four existing subscription records.

At this stage:

- Four snapshot records were created.
- Each subscription had one version.
- All four records had `dbt_valid_to = NULL`.
- Each record received a unique `dbt_scd_id`.

### 8.2 Snapshot Metadata Columns

dbt automatically generated metadata columns:

| Column | Purpose |
|---|---|
| `dbt_valid_from` | Timestamp when this version became valid. |
| `dbt_valid_to` | Timestamp when this version stopped being valid. |
| `dbt_scd_id` | Unique identifier for a particular historical version. |
| `dbt_updated_at` | Timestamp associated with the snapshot version. |

For the initial snapshot, all four records had the same `dbt_valid_from` timestamp:

`2026-12-10 13:00:09.142448`

All four records had `dbt_valid_to = NULL`, indicating that they were the current versions.

## 9. Scenario 1 – Subscription Plan and Price Change

We simulated a subscription upgrade.

Initially, subscription 102 had:

| Subscription ID | Plan | Monthly Price | Status |
|---|---|---:|---|
| 102 | Pro | 2000 | Active |

We updated the source table:

```sql id="n1jz8f"
UPDATE public.raw_subscriptions
SET
    plan_name = 'Enterprise',
    monthly_price = 3000.00
WHERE subscription_id = 102;
```

We verified the updated source record:

```sql id="a3g6cd"
SELECT *
FROM public.raw_subscriptions
WHERE subscription_id = 102;
```

The updated values were:

| Subscription ID | Plan | Monthly Price | Status |
|---|---|---:|---|
| 102 | Enterprise | 3000 | Active |

We then executed the snapshot again:

```bash id="o4wx6f"
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main snapshot --select snap_subscriptions
```

### 9.1 Result of the Plan Change

dbt detected changes in both `plan_name` and `monthly_price`.

Instead of overwriting the existing record, dbt:

1. Updated the old Pro record's `dbt_valid_to`.
2. Inserted a new Enterprise record.
3. Preserved the old version for historical analysis.

The resulting history:

| Subscription ID | Plan | Price | Valid From | Valid To |
|---|---|---:|---|---|
| 102 | Pro | 2000 | 13:00:09 | 13:15:21 |
| 102 | Enterprise | 3000 | 13:15:21 | NULL |

The new version received a different `dbt_scd_id`.

This demonstrates how SCD Type 2 preserves the previous subscription state.

## 10. Scenario 2 – Subscription Status Change

Next, we tested whether the snapshot could detect a change in subscription status without any plan or price change.

Initially, subscription 103 had:

| Subscription ID | Plan | Monthly Price | Status |
|---|---|---:|---|
| 103 | Pro | 2000 | Active |

We updated only the status:

```sql id="wb7myv"
UPDATE public.raw_subscriptions
SET status = 'cancelled'
WHERE subscription_id = 103;
```

We then executed the snapshot again:

```bash id="9fndhb"
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main snapshot --select snap_subscriptions
```

### 10.1 Result of the Status Change

dbt detected the change because `status` was included in `check_cols`.

The resulting history:

| Subscription ID | Plan | Price | Status | Valid From | Valid To |
|---|---|---:|---|---|---|
| 103 | Pro | 2000 | Active | 13:00:09 | 13:42:33 |
| 103 | Pro | 2000 | Cancelled | 13:42:33 | NULL |

Notice that:

- The plan remained Pro.
- The monthly price remained 2000.
- Only the status changed.
- dbt still created a new historical version.

This validated that the check strategy monitors each configured column independently.

## 11. Querying Current and Historical Records

Snapshots are useful only when we can retrieve the historical information correctly.

### 11.1 Query Current Subscription Versions

To retrieve only the latest version of each subscription:

```sql id="a6o0td"
SELECT *
FROM snapshots.snap_subscriptions
WHERE dbt_valid_to IS NULL
ORDER BY subscription_id;
```

Expected result: Four rows.

Why?

Every subscription has one current version. The current version is identified by `dbt_valid_to IS NULL`.

### 11.2 Query Complete History for a Subscription

To retrieve every version of subscription 102:

```sql id="4n7rg2"
SELECT
    subscription_id,
    plan_name,
    monthly_price,
    dbt_valid_from,
    dbt_valid_to
FROM snapshots.snap_subscriptions
WHERE subscription_id = 102
ORDER BY dbt_valid_from;
```

Expected result:

| Subscription ID | Plan | Price | Valid From | Valid To |
|---|---|---:|---|---|
| 102 | Pro | 2000 | 13:00:09 | 13:15:21 |
| 102 | Enterprise | 3000 | 13:15:21 | NULL |

### 11.3 Validate Total, Current, and Historical Versions

We used conditional aggregation to validate the final snapshot state:

```sql id="c9mhb4"
SELECT
    COUNT(*) AS total_versions,
    COUNT(*) FILTER (
        WHERE dbt_valid_to IS NULL
    ) AS current_versions,
    COUNT(*) FILTER (
        WHERE dbt_valid_to IS NOT NULL
    ) AS historical_versions
FROM snapshots.snap_subscriptions;
```

Actual output:

| Total Versions | Current Versions | Historical Versions |
|---:|---:|---:|
| 6 | 4 | 2 |

Interpretation:

- Six total records exist in the snapshot.
- Four records represent the current state of the four subscriptions.
- Two records represent previous historical versions.
- No previous version was overwritten or deleted during these tests.

## 12. Final Snapshot State

The final snapshot contained:

| Subscription ID | Version Count | Current Plan | Current Status |
|---|---:|---|---|
| 101 | 1 | Starter | Cancelled |
| 102 | 2 | Enterprise | Active |
| 103 | 2 | Pro | Cancelled |
| 104 | 1 | Starter | Active |

The total number of snapshot records was six.

## 13. Important Concepts and Production Considerations

### 13.1 Snapshots vs Incremental Models

Both snapshots and incremental models help manage data efficiently, but they solve different problems.

| Aspect | Incremental Model | Snapshot |
|---|---|---|
| Primary purpose | Process new or changed records incrementally | Preserve historical versions of changing records |
| Historical tracking | Not automatic | Built in |
| Typical use case | Large fact tables and event data | Changing dimension attributes |
| Change detection | Defined through model logic and filters | Configured using timestamp or check strategy |
| Version history | Depends on model design | Automatically maintained through validity metadata |
| Execution | `dbt run` | `dbt snapshot` |

Example:

- An incremental payments model processes new or updated payment records.
- A subscription snapshot preserves the history of plan, price, and status changes.

An incremental model can also be designed to retain history, but that requires explicit logic. A snapshot provides a built-in SCD Type 2 pattern.

### 13.2 Timestamp vs Check Strategy

| Aspect | Timestamp Strategy | Check Strategy |
|---|---|---|
| Change detection | Uses an `updated_at` column | Compares selected columns |
| Required source field | Reliable update timestamp | No update timestamp required |
| Configuration | `strategy='timestamp'` | `strategy='check'` |
| Additional configuration | `updated_at` | `check_cols` |
| Main consideration | Timestamp must update whenever tracked data changes | Every relevant attribute must be included in `check_cols` |

A reliable source `updated_at` field is generally preferable when available because it provides a straightforward way to detect source changes.

The check strategy is useful when the source does not maintain a trustworthy update timestamp.

### 13.3 Snapshot Execution Frequency

Snapshots capture changes when they execute.

For example:

1. Snapshot runs at 10 AM.
2. A subscription changes at 11 AM.
3. It changes again at 12 PM.
4. The next snapshot runs at 1 PM.

The snapshot may only capture the state observed at 1 PM. It cannot necessarily reconstruct the intermediate 11 AM state.

Therefore, snapshot scheduling should reflect the required historical accuracy.

### 13.4 Important Limitations

- Snapshots are not automatically executed by `dbt run`; they require `dbt snapshot` or an orchestrated workflow.
- A snapshot cannot reconstruct changes that occurred before its first execution.
- Changes between snapshot runs may be missed.
- The `unique_key` must uniquely identify each source entity.
- The selected `check_cols` must cover all attributes whose changes matter.
- If a source record is deleted, snapshot handling depends on the configured deletion behavior and strategy.
- Snapshot history can grow over time, so storage and retention requirements should be considered.
- Snapshot validity timestamps represent when dbt observed the change, not necessarily the exact time the business event occurred.

### 13.5 Validity Interval Interpretation

A historical version can be interpreted using:

- `dbt_valid_from`: inclusive beginning of the validity period.
- `dbt_valid_to`: exclusive end of the validity period.
- `dbt_valid_to IS NULL`: current version.

This allows us to reconstruct the state of a subscription at a particular point in time.

For example, to find the version of subscription 102 valid at a specified timestamp:

```sql id="k5g1e2"
SELECT *
FROM snapshots.snap_subscriptions
WHERE subscription_id = 102
  AND dbt_valid_from <= TIMESTAMP '2026-12-10 13:10:00'
  AND (
      dbt_valid_to > TIMESTAMP '2026-12-10 13:10:00'
      OR dbt_valid_to IS NULL
  );
```

This query retrieves the Pro version because the selected timestamp falls within its validity interval.

## 14. Interview Takeaways

### Q1. What is a dbt snapshot?

A dbt snapshot captures changes in source records over time and maintains historical versions using an SCD Type 2 approach.

### Q2. What is the difference between SCD Type 1 and Type 2?

Type 1 overwrites old values, while Type 2 preserves historical versions by inserting a new record when tracked attributes change.

### Q3. What are the two common dbt snapshot strategies?

- Timestamp strategy: detects changes using a reliable `updated_at` field.
- Check strategy: detects changes by comparing configured columns.

### Q4. What is the purpose of `unique_key`?

It identifies the business entity being tracked and allows dbt to match source records with existing snapshot