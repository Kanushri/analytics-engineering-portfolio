# Day 11 – dbt Sources and Freshness

## 1. Learning Objectives

- Understand dbt sources and source freshness.
- Understand the purpose of loaded_at_field.
- Configure warning and error thresholds.
- Execute dbt source freshness checks.
- Simulate stale source data and observe warning and error results.
- Understand why ingestion timestamps matter in production data pipelines.

## 2. What Is Source Freshness?

A dbt model can execute successfully even when its upstream source data
has not been updated for a long time.

Source freshness helps monitor whether source data is arriving within
the expected time window.

It checks the latest available timestamp in a source table against
configured freshness thresholds.

This is particularly important for production reporting pipelines,
where stale source data can lead to outdated dashboards and metrics.

## 3. Inspecting the Existing Source Table

The existing raw_subscriptions table contained:

- subscription_id
- customer_id
- plan_name
- monthly_price
- start_date
- end_date
- status

It did not contain an updated_at or ingestion timestamp.

We inspected its schema using:

```sql
SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'raw_subscriptions'
ORDER BY ordinal_position;
```

### Important distinction

Business timestamps and ingestion timestamps represent different things.

- start_date: When a subscription started.
- end_date: When a subscription ended.
- updated_at: When a source record was last modified.
- ingested_at: When the record was loaded into the data platform.

Business dates should not automatically be used to monitor ingestion
freshness.

## 4. Adding an Ingestion Timestamp

For this exercise, we added an ingestion timestamp to simulate
a column populated by an ingestion pipeline.

```sql
ALTER TABLE public.raw_subscriptions
ADD COLUMN ingested_at TIMESTAMP;
```

We populated the existing records:

```sql
UPDATE public.raw_subscriptions
SET ingested_at = CURRENT_TIMESTAMP;
```

We verified the values:

```sql
SELECT
    subscription_id,
    status,
    ingested_at
FROM public.raw_subscriptions
ORDER BY subscription_id;
```

In production, the ingestion process should populate this timestamp
automatically.

## 5. Configuring Source Freshness

File:
models/staging/sources.yml

Configuration:

```yaml
version: 2

sources:
  - name: raw
    schema: public
    tables:
      - name: raw_customers

      - name: raw_subscriptions
        loaded_at_field: ingested_at
        freshness:
          warn_after:
            count: 1
            period: day
          error_after:
            count: 2
            period: day

      - name: raw_payments
```

### Configuration explanation

**loaded_at_field**

Identifies the timestamp column dbt uses to calculate source freshness.

**warn_after**

Defines when dbt should report a warning.

Our configuration:
- Count: 1
- Period: day

**error_after**

Defines when dbt should report an error.

Our configuration:
- Count: 2
- Period: day

The warning threshold is less severe than the error threshold.

## 6. Parsing and Running Freshness Checks

We first validated the project:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main parse
```

The project parsed successfully.

Our first attempt used:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main source freshness --select raw.raw_subscriptions
```

dbt returned:

```text
[WARNING]: The selection criterion 'raw.raw_subscriptions'
does not match any enabled nodes
Nothing to do.
```

This did not execute a freshness check.

We then ran freshness for all configured sources:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main source freshness
```

Result:

```text
1 of 1 START freshness of raw.raw_subscriptions
1 of 1 PASS freshness of raw.raw_subscriptions
```

The source passed because its latest ingestion timestamp was recent.

Note: Only raw_subscriptions had freshness configured, so it was
the only source evaluated.

## 7. Simulating Stale Source Data

We tested three scenarios to understand how the thresholds behave.

### Scenario A – Healthy Source

The initial ingestion timestamp was set to the current timestamp.

Result:

```text
PASS freshness of raw.raw_subscriptions
```

The source was within the one-day warning threshold.

### Scenario B – Warning Threshold

We moved the ingestion timestamp 36 hours into the past:

```sql
UPDATE public.raw_subscriptions
SET ingested_at = CURRENT_TIMESTAMP - INTERVAL '36 hours';
```

We executed:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main source freshness
```

Result:

```text
WARN freshness of raw.raw_subscriptions
```

36 hours exceeded the one-day warning threshold but remained
within the two-day error threshold.

### Scenario C – Error Threshold

We moved the ingestion timestamp 60 hours into the past:

```sql
UPDATE public.raw_subscriptions
SET ingested_at = CURRENT_TIMESTAMP - INTERVAL '60 hours';
```

We executed the freshness command again.

Result:

```text
ERROR STALE freshness of raw.raw_subscriptions
```

60 hours exceeded the two-day error threshold.

### Scenario D – Recovery

We restored the timestamps:

```sql
UPDATE public.raw_subscriptions
SET ingested_at = CURRENT_TIMESTAMP;
```

We ran the freshness command again.

Result:

```text
PASS freshness of raw.raw_subscriptions
```

This demonstrated the complete lifecycle:

Healthy source → Warning → Error → Recovery.

## 8. Understanding the Results

| Source age | Expected result | Reason |
|---|---|---|
| Within 1 day | PASS | Within warning threshold |
| 36 hours | WARN | Exceeds 1 day |
| 60 hours | ERROR STALE | Exceeds 2 days |
| Restored timestamp | PASS | Freshness recovered |

The actual freshness calculation uses the latest timestamp in the
source table, not the age of every individual row.

## 9. Important Production Considerations

### Reliable ingestion timestamps

The timestamp must represent when data was actually loaded or updated.
An incorrect timestamp can make stale data appear fresh.

### Freshness thresholds

Thresholds should reflect the expected ingestion frequency and
business requirements.

For example, a source expected every hour may need tighter thresholds
than a source refreshed daily.

### Monitoring and orchestration

Source freshness checks should be scheduled as part of the data
pipeline so that stale data is detected regularly.

A freshness check is only useful if failures and warnings are
monitored and acted upon.

### Source freshness versus data tests

These serve different purposes:

- Source freshness checks whether data is arriving on time.
- Data tests check the quality and validity of the data.

A source can be fresh but still contain invalid records.
A source can also contain valid records but be stale.

Both checks are important.

## 10. Interview Questions

**1. What is dbt source freshness?**

It monitors whether source data has been updated within an expected
time window using a configured timestamp field.

**2. What is loaded_at_field?**

It specifies the timestamp column dbt uses to evaluate source freshness.

**3. What is the difference between warn_after and error_after?**

warn_after defines when a freshness warning is raised.
error_after defines when the source is considered stale and an error
is reported.

**4. Can a dbt model run successfully even when its source is stale?**

Yes. Model execution and source freshness monitoring are separate
operations. Freshness checks help identify stale upstream data.

**5. What is the difference between source freshness and data tests?**

Freshness monitors data arrival time. Data tests validate data quality,
such as uniqueness, null values, relationships, and accepted values.

**6. Why should we not use a business date as an ingestion timestamp?**

A business date represents an event or business activity, whereas
an ingestion timestamp represents when the data entered the platform.
They measure different things.

**7. What happens if the source table has no timestamp column?**

A suitable ingestion or update timestamp needs to be made available
through the ingestion process or source design before freshness
can be monitored reliably.

## 11. Key Takeaways

- Understood dbt source freshness and its purpose.
- Configured loaded_at_field.
- Implemented warning and error thresholds.
- Executed freshness checks.
- Simulated healthy, stale-warning, and stale-error scenarios.
- Restored source freshness and validated recovery.
- Understood the distinction between ingestion timestamps,
  business dates, and data quality tests.

Day 11 completed.
