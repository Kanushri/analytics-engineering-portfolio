# Day 8 – dbt Documentation & Lineage

## 1. Objective

Learn how to document dbt models and columns, define model grain, generate dbt documentation, and understand data lineage through the dbt DAG.

## 2. Model-Level Documentation

Added descriptions to models across three dbt layers:

- **Staging:** Cleaned source data, with one row per underlying business entity.
- **Intermediate:** Enriched payment transactions with customer and subscription attributes.
- **Marts:** Analytics-ready payment transactions for downstream reporting and analysis.

Model descriptions explain what each model represents and its grain.

## 3. Column-Level Documentation

Added descriptions for important columns, including:

- Primary identifiers such as `payment_id`, `customer_id`, and `subscription_id`.
- Business attributes such as `customer_name`, `country`, and `plan_name`.
- Transaction attributes such as `payment_date`, `amount`, and `payment_status`.

This helps analysts and stakeholders understand the meaning of fields without inspecting the SQL implementation.

## 4. YAML Documentation Structure

dbt uses YAML files to describe models and their columns.

Documentation is maintained separately from SQL transformation logic, making it easier to maintain and review.

Files created or updated:

- `models/staging/schema.yml`
- `models/intermediate/schema.yml`
- `models/marts/schema.yml`

## 5. Generating dbt Documentation

Commands used:

```bash
dbt parse
dbt docs generate
dbt docs serve
```

- `dbt parse` validates project configuration and parses the project.
- `dbt docs generate` generates the documentation catalog.
- `dbt docs serve` starts a local website for exploring documentation and lineage.

The catalog was successfully generated with:

- 6 models
- 14 data tests
- 3 sources
- 477 macros

## 6. Understanding Data Lineage

The dbt DAG represents dependencies between sources and models.

Our project lineage:

```text
raw_customers → stg_customers
raw_payments → stg_payments
raw_subscriptions → stg_subscriptions

staging models
      ↓
int_payments_enriched
      ↓
fct_payments
```

The `source()` function establishes dependencies on raw source tables, while `ref()` establishes dependencies between dbt models.

These dependencies allow dbt to build the DAG automatically.

## 7. Key Learnings

- Model descriptions explain the purpose of transformations.
- Column descriptions establish shared understanding of business fields.
- Grain defines what one row represents in a model.
- `source()` and `ref()` create traceable dependencies.
- dbt documentation makes data models more discoverable and maintainable.
- Lineage helps identify upstream dependencies and downstream impact when a model changes.

## 8. Validation

Successfully executed `dbt parse` and `dbt docs generate` using dbt Core 1.12.5 with the PostgreSQL adapter 1.11.0.

Documentation catalog generated successfully.