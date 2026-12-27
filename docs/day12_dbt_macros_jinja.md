# Day 12 – dbt Macros & Jinja Fundamentals

## 1. Objective

Learn how dbt uses Jinja templating and macros to generate reusable, dynamic SQL.

Topics covered:
- Jinja variables and expressions
- Conditional statements and loops
- Creating and calling reusable macros
- Macro arguments and default values
- Generating dynamic CASE expressions
- `var()` for dbt project variables
- `env_var()` for environment variables
- `run_query()` for executing SQL and using query results in Jinja

---

## 2. Jinja Fundamentals

Jinja is a templating language used by dbt to dynamically generate SQL before the SQL is executed by the database.

Three important Jinja syntax patterns:

| Syntax | Purpose |
|---|---|
| `{{ }}` | Evaluates an expression and outputs its result |
| `{% %}` | Executes control statements such as set, if, for |
| `{# #}` | Adds comments that do not appear in compiled SQL |

### 2.1 Jinja Variables

Created `models/staging/jinja_basics.sql`:

```sql
{% set country = 'India' %}
{% set tax_rate = 0.18 %}

SELECT
    '{{ country }}' AS country_name,
    {{ tax_rate }} AS tax_rate,
    1000 AS base_amount,
    1000 * (1 + {{ tax_rate }}) AS amount_with_tax
```

**Compiled SQL:**

```sql
SELECT
    'India' AS country_name,
    0.18 AS tax_rate,
    1000 AS base_amount,
    1000 * (1 + 0.18) AS amount_with_tax
```

The Jinja variables are evaluated before the database receives the SQL.

### 2.2 Conditional Statements and Loops

Created `models/staging/jinja_control_structures.sql`:

```sql
{% set revenue = 7500 %}
{% set statuses = ['completed', 'pending', 'failed'] %}

SELECT
    {{ revenue }} AS monthly_revenue,

    {% if revenue >= 10000 %}
        'High'
    {% elif revenue >= 5000 %}
        'Medium'
    {% else %}
        'Low'
    {% endif %} AS revenue_category,

    {% for status in statuses %}
        '{{ status }}'
        {% if not loop.last %},{% endif %}
    {% endfor %}
    AS payment_statuses
```

The conditional generates a revenue category based on the variable value.

The loop generates comma-separated SQL expressions from the list of statuses. These are separate expressions, not a database array.

Useful Jinja loop features:
- `loop.last`: identifies the last iteration.
- `loop.index`: provides a 1-based iteration number.
- `loop.first`: identifies the first iteration.

---

## 3. Creating Reusable dbt Macros

Macros are reusable Jinja functions that generate SQL.

They are generally stored in the `macros/` directory.

### 3.1 First Macro – String Cleaning

Created `macros/clean_string.sql`:

```sql
{% macro clean_string(column_name) %}
    UPPER(TRIM({{ column_name }}))
{% endmacro %}
```

Called from `models/staging/jinja_macro_demo.sql`:

```sql
SELECT
    customer_id,
    {{ clean_string('customer_name') }} AS customer_name
FROM {{ source('raw', 'raw_customers') }}
```

The macro generates:

```sql
UPPER(TRIM(customer_name))
```

This avoids repeatedly writing the same cleaning logic across models.

### 3.2 Macro Arguments and Default Values

Created `macros/standardize_text.sql`:

```sql
{% macro standardize_text(column_name, case_type='upper') %}

    {% if case_type == 'upper' %}
        UPPER(TRIM({{ column_name }}))

    {% elif case_type == 'lower' %}
        LOWER(TRIM({{ column_name }}))

    {% else %}
        TRIM({{ column_name }})

    {% endif %}

{% endmacro %}
```

Called from `models/staging/standardize_text_demo.sql`:

```sql
SELECT
    customer_id,
    {{ standardize_text('customer_name') }} AS customer_name,
    {{ standardize_text('email', 'lower') }} AS email,
    {{ standardize_text('country', 'upper') }} AS country
FROM {{ source('raw', 'raw_customers') }}
```

Expected SQL transformations:

| Column | Macro call | Generated logic |
|---|---|---|
| customer_name | Default argument | UPPER(TRIM()) |
| email | lower | LOWER(TRIM()) |
| country | upper | UPPER(TRIM()) |

The default argument means callers do not have to provide `case_type` every time.

### 3.3 Dynamic CASE Expression Using a Macro

Created `macros/map_subscription_status.sql`:

```sql
{% macro map_subscription_status(column_name) %}

    {% set status_mapping = {
        'active': 'Active Subscription',
        'cancelled': 'Cancelled Subscription'
    } %}

    CASE
        {% for source_status, label in status_mapping.items() %}
            WHEN {{ column_name }} = '{{ source_status }}'
                THEN '{{ label }}'
        {% endfor %}
        ELSE 'Unknown'
    END

{% endmacro %}
```

Created `models/intermediate/int_subscription_status_labels.sql`:

```sql
SELECT
    subscription_id,
    customer_id,
    plan_name,
    status,
    {{ map_subscription_status('status') }} AS status_label
FROM {{ ref('stg_subscriptions') }}
```

The macro generates a SQL CASE expression from the mapping dictionary.

Validated output:

| Subscription ID | Status | Status label |
|---:|---|---|
| 101 | cancelled | Cancelled Subscription |
| 102 | active | Active Subscription |
| 103 | cancelled | Cancelled Subscription |
| 104 | active | Active Subscription |

This is useful when the same mapping logic needs to be reused across multiple models.

---

## 4. dbt Variables – `var()`

The `var()` function allows configurable values to be passed into dbt models and macros.

Added to `dbt_project.yml`:

```yaml
vars:
  premium_price_threshold: 2500
```

Created `models/intermediate/int_subscription_price_category.sql`:

```sql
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
```

### Testing a CLI override

Default value:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select int_subscription_price_category
```

Override the variable:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select int_subscription_price_category --vars '{"premium_price_threshold": 3000}'
```

The compiled SQL reflected the configured threshold:
- Default compilation: 2500
- CLI override: 3000

**Why this matters:** The same model can be reused with different business thresholds without changing its SQL code.

---

## 5. Environment Variables – `env_var()`

The `env_var()` function reads values from the operating system environment.

Created `models/staging/jinja_env_var_demo.sql`:

```sql
SELECT
    '{{ env_var("DBT_TARGET_ENV", "development") }}'
        AS environment_name
```

Tested without an environment variable:

```bash
unset DBT_TARGET_ENV
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select jinja_env_var_demo
```

Expected value:

```sql
'development' AS environment_name
```

Tested with an environment variable:

```bash
export DBT_TARGET_ENV=production
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select jinja_env_var_demo
```

Expected value:

```sql
'production' AS environment_name
```

Reset the variable:

```bash
unset DBT_TARGET_ENV
```

### `var()` vs `env_var()`

| Feature | `var()` | `env_var()` |
|---|---|---|
| Reads from | dbt project or CLI | Operating system environment |
| Typical use | Business thresholds and model configuration | Environment-specific configuration and credentials |
| Override method | `--vars` | Export an environment variable |
| Example | `var('premium_price_threshold')` | `env_var('DBT_TARGET_ENV')` |

Never hardcode credentials in SQL or commit them to Git. Use secure environment variables or an appropriate secrets-management solution.

---

## 6. Dynamic SQL with `run_query()`

`run_query()` executes a SQL query and makes its result available to Jinja.

This allows dbt to generate SQL based on data already present in the database.

Created `macros/generate_status_case.sql`:

```sql
{% macro generate_status_case(column_name) %}

    {% set status_query %}
        SELECT DISTINCT status
        FROM {{ ref('stg_subscriptions') }}
        WHERE status IS NOT NULL
        ORDER BY status
    {% endset %}

    {% set status_results = run_query(status_query) %}

    CASE
        {% if execute and status_results is not none %}
            {% for row in status_results %}
                WHEN {{ column_name }} = '{{ row[0] }}'
                    THEN '{{ row[0] | title }}'
            {% endfor %}
        {% endif %}
        ELSE 'Unknown'
    END

{% endmacro %}
```

Created `models/intermediate/int_subscription_status_dynamic.sql`:

```sql
SELECT
    subscription_id,
    customer_id,
    plan_name,
    status,
    {{ generate_status_case('status') }} AS status_label
FROM {{ ref('stg_subscriptions') }}
```

### How it works

1. `status_query` stores a SQL query that retrieves distinct subscription statuses.
2. `run_query()` executes the query.
3. The result is stored in `status_results`.
4. The Jinja loop iterates through the returned rows.
5. `row[0]` accesses the first column of each returned row.
6. The `title` filter converts values such as `active` into `Active`.
7. A CASE expression is generated using the returned values.
8. The `ELSE` clause handles unexpected values.

The `execute` condition is important because dbt has parsing phases where SQL is not being executed against the database. During parsing, `execute` is false and `run_query()` does not provide query results. The guard prevents the macro from trying to iterate over unavailable results.

### Validation

Compiled and executed the model:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select int_subscription_status_dynamic

/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main run --select int_subscription_status_dynamic
```

Verified in PostgreSQL:

```sql
SELECT
    subscription_id,
    status,
    status_label
FROM analytics.int_subscription_status_dynamic
ORDER BY subscription_id;
```

Expected output:

| Subscription ID | Status | Status label |
|---:|---|---|
| 101 | cancelled | Cancelled |
| 102 | active | Active |
| 103 | cancelled | Cancelled |
| 104 | active | Active |

### Important considerations

- `run_query()` requires a database connection when it executes a query.
- It returns an agate table result that can be iterated over in Jinja.
- Data-dependent SQL generation can make compilation dependent on the current database state.
- Use `execute` guards when accessing query results.
- Do not use `run_query()` when a simpler static macro or ordinary SQL expression is sufficient.
- Be careful when inserting database values into generated SQL. Quote and validate values appropriately, especially if they are not controlled reference data.

---

## 7. Commands Used

All dbt commands were executed using dbt Core explicitly because the local environment also has a dbt Fusion preview installation.

General command pattern:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main <command>
```

Useful commands from this session:

```bash
# Compile a specific model
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main compile --select int_subscription_status_dynamic

# Run a specific model
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main run --select int_subscription_status_dynamic

# Inspect compiled SQL
cat target/compiled/analytics_engineering_portfolio/models/intermediate/int_subscription_status_dynamic.sql
```

---

## 8. Key Learnings

1. Jinja allows SQL to be generated dynamically before execution.
2. Variables, conditions, and loops reduce repetitive SQL code.
3. Macros make common transformations reusable across dbt models.
4. Macro arguments and defaults make reusable logic flexible.
5. `var()` makes business configuration adjustable without editing model SQL.
6. `env_var()` reads environment-specific values and can support secure configuration.
7. `run_query()` allows query results to influence generated SQL.
8. The `execute` variable helps distinguish dbt parsing from execution contexts.
9. Compiled SQL should be inspected to understand what dbt actually sends to the database.

---

## 9. Interview Questions

**Q1. What is Jinja in dbt?**

Jinja is a templating language used by dbt to dynamically generate SQL through variables, expressions, loops, conditions, and macros.

**Q2. What is a dbt macro?**

A macro is a reusable block of Jinja code that generates SQL. It helps centralize repeated transformations and business logic.

**Q3. What is the difference between a macro and a model?**

A model represents a SQL transformation that dbt materializes as a view, table, incremental model, or another supported materialization. A macro generates reusable SQL logic but does not independently materialize a database object.

**Q4. What is the difference between `var()` and `env_var()`?**

`var()` reads variables configured in dbt project configuration or supplied through the CLI. `env_var()` reads operating system environment variables.

**Q5. What does `run_query()` do?**

It executes a SQL query and returns the result for use in Jinja. This can be used to generate SQL dynamically based on database contents.

**Q6. Why do we use `if execute` with `run_query()`?**

Because dbt has parsing contexts where SQL is not executed against the database. The guard prevents the macro from trying to process query results that are unavailable during parsing.

**Q7. What is the difference between `ref()` and `source()`?**

`ref()` references another dbt model or resource and creates a dependency in the DAG. `source()` references a declared upstream source table.

---

## 10. Day 12 Completion

**Topic:** dbt Macros & Jinja Fundamentals

**Status:** Completed

Implemented and validated:
- Jinja variables, conditionals, and loops.
- Reusable text-cleaning and standardization macros.
- Dynamic CASE expressions using macro mappings.
- Configurable business thresholds with `var()`.
- Environment-specific values with `env_var()`.
- Data-driven SQL generation using `run_query()`.

**Outcome:** Built a practical understanding of how dbt generates reusable and configurable SQL, moving beyond static SQL transformations.