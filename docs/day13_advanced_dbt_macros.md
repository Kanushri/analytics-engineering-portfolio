# Day 13 – Advanced dbt Macros & Reusable SQL Patterns

## 1. Objective

Learn how to build more flexible and reusable dbt macros using Jinja collections and database adapter dispatching.

Topics covered:
- List-driven macros
- Macro composition
- Dictionary-driven macros
- Dynamic SQL generation
- `adapter.dispatch()`
- Database-specific macro implementations
- Practical considerations for macro design

---

## 2. List-driven macros

### Problem

When multiple columns require the same transformation, writing individual macro calls creates repetitive SQL.

For example:

```sql
UPPER(TRIM(customer_name)) AS customer_name,
UPPER(TRIM(country)) AS country
```

### Implementation

Created `macros/standardize_columns.sql`:

```sql
{% macro standardize_columns(columns, case_type='upper') %}

    {% for column in columns %}

        {{ standardize_text(column, case_type) }}
        AS {{ column }}

        {% if not loop.last %},{% endif %}

    {% endfor %}

{% endmacro %}
```

This macro accepts:
- A list of column names.
- An optional transformation type.

It loops through the list and calls the existing `standardize_text()` macro created on Day 12.

This is an example of **macro composition**, where one macro calls another reusable macro.

### Demonstration model

Created `models/staging/multi_column_macro_demo.sql`:

```sql
SELECT
    customer_id,

    {{ standardize_columns(
        ['customer_name', 'country'],
        'upper'
    ) }},

    signup_date

FROM {{ source('raw', 'raw_customers') }}
```

### Generated SQL

```sql
SELECT
    customer_id,
    UPPER(TRIM(customer_name)) AS customer_name,
    UPPER(TRIM(country)) AS country,
    signup_date
FROM public.raw_customers
```

### Validation

The model compiled and executed successfully.

Verified PostgreSQL output:

| customer_id | customer_name | country | signup_date |
|---:|---|---|---|
| 1 | ACME CORP | INDIA | 2026-01-10 |
| 2 | BRIGHT LTD | USA | 2026-02-05 |
| 3 | NOVA INC | INDIA | 2026-02-18 |

The text columns were standardized while the date column remained unchanged.

**Key learning:** A list-driven macro can generate repetitive SQL expressions for multiple columns using a single macro call.

---

## 3. Dictionary-driven macros

### Problem

The previous macro applies the same transformation to every column in a list.

However, different columns may need different transformations.

Example:

| Column | Transformation |
|---|---|
| customer_name | UPPER + TRIM |
| country | LOWER + TRIM |

### Implementation

Created `macros/standardize_columns_by_type.sql`:

```sql
{% macro standardize_columns_by_type(column_config) %}

    {% for column, case_type in column_config.items() %}

        {{ standardize_text(column, case_type) }}
        AS {{ column }}

        {% if not loop.last %},{% endif %}

    {% endfor %}

{% endmacro %}
```

The macro accepts a dictionary containing column names and their transformation types.

The `.items()` method allows Jinja to iterate through both the dictionary key and its value.

### Demonstration model

Created `models/staging/dictionary_macro_demo.sql`:

```sql
SELECT
    customer_id,

    {{ standardize_columns_by_type({
        'customer_name': 'upper',
        'country': 'lower'
    }) }},

    signup_date

FROM {{ source('raw', 'raw_customers') }}
```

### Generated SQL

```sql
SELECT
    customer_id,
    UPPER(TRIM(customer_name)) AS customer_name,
    LOWER(TRIM(country)) AS country,
    signup_date
FROM public.raw_customers
```

### Validation

The model compiled and executed successfully.

Verified output:

| customer_id | customer_name | country |
|---:|---|---|
| 1 | ACME CORP | india |
| 2 | BRIGHT LTD | usa |
| 3 | NOVA INC | india |

**Key learning:** Dictionary-driven macros allow transformation rules to be configured independently for each column.

This is more flexible than applying a single transformation to an entire list.

---

## 4. Database-specific macros using `adapter.dispatch()`

### Problem

Different database platforms support different SQL syntax.

For example, calculating the difference between two dates can require different functions or expressions.

| Database | Example |
|---|---|
| PostgreSQL | `end_date::date - start_date::date` |
| Snowflake | `DATEDIFF(day, start_date, end_date)` |
| BigQuery | `DATE_DIFF(end_date, start_date, DAY)` |

A macro containing PostgreSQL-specific syntax may not work when used with another database adapter.

### What is adapter.dispatch()?

`adapter.dispatch()` selects a macro implementation based on the active dbt adapter.

It allows a common macro interface to have different database-specific implementations.

### Implementation

Created `macros/date_diff_days.sql`:

```sql
{% macro date_diff_days(start_date, end_date) %}

    {{ return(
        adapter.dispatch(
            'date_diff_days',
            'analytics_engineering_portfolio'
        )(start_date, end_date)
    ) }}

{% endmacro %}


{% macro postgres__date_diff_days(start_date, end_date) %}

    ({{ end_date }}::date - {{ start_date }}::date)

{% endmacro %}


{% macro default__date_diff_days(start_date, end_date) %}

    {{ exceptions.raise_compiler_error(
        'date_diff_days is not implemented for this database adapter.'
    ) }}

{% endmacro %}
```

### Understanding the implementation

**Public macro:**

`date_diff_days()` is the common interface called by dbt models.

**PostgreSQL implementation:**

`postgres__date_diff_days()` contains PostgreSQL-specific date subtraction syntax.

**Default implementation:**

`default__date_diff_days()` raises a compilation error when no supported implementation is available.

This is deliberate: it is safer to fail explicitly than silently execute unsupported SQL.

### Demonstration model

Created `models/intermediate/int_customer_signup_age.sql`:

```sql
SELECT
    customer_id,
    customer_name,
    country,
    signup_date,

    {{ date_diff_days(
        'signup_date',
        'CURRENT_DATE'
    ) }} AS days_since_signup

FROM {{ source('raw', 'raw_customers') }}
```

### Generated SQL

```sql
SELECT
    customer_id,
    customer_name,
    country,
    signup_date,
    (CURRENT_DATE::date - signup_date::date)
        AS days_since_signup
FROM public.raw_customers
```

The compiled SQL confirms that the PostgreSQL-specific implementation was selected.

### Validation

The model compiled and executed successfully.

Verified PostgreSQL output on 31 December 2026:

| Customer | Signup date | Days since signup |
|---|---|---:|
| Acme Corp | 2026-01-10 | 355 |
| Bright Ltd | 2026-02-05 | 329 |
| Nova Inc | 2026-02-18 | 316 |

**Key learning:** `adapter.dispatch()` selects an implementation; it does not automatically translate SQL between database platforms.

To support another adapter, we would need to implement the appropriate database-specific macro.

---

## 5. Comparison of macro patterns

| Pattern | Input | Main purpose |
|---|---|---|
| List-driven | List of columns | Apply the same transformation to multiple columns |
| Dictionary-driven | Column-to-transformation mapping | Apply different transformations to different columns |
| Adapter dispatch | SQL arguments | Select database-specific implementations |

### When to use each pattern

**List-driven macros**
- Repeated standardization across many columns.
- Common transformations in multiple staging models.

**Dictionary-driven macros**
- Column-specific transformation rules.
- Configurable standardization logic.

**Adapter dispatch**
- Reusable dbt packages.
- Projects supporting multiple warehouse adapters.
- Database-specific implementations behind a common interface.

Avoid introducing macros when straightforward SQL is easier to read and maintain.

---

## 6. Important concepts learned

1. Jinja lists and dictionaries can be used to configure SQL generation.
2. Jinja loops reduce repetitive SQL.
3. Macros can call other macros, enabling macro composition.
4. `.items()` provides dictionary keys and values during iteration.
5. `loop.last` helps generate valid comma-separated SQL.
6. `adapter.dispatch()` supports database-specific macro implementations.
7. A common macro interface can hide implementation differences between database platforms.
8. Compiling and inspecting SQL is important before executing a macro-generated model.

---

## 7. Interview questions

**Q1. What is macro composition in dbt?**

Macro composition means calling one macro from another. It allows reusable transformation logic to be combined into more flexible macros.

**Q2. What is the difference between list-driven and dictionary-driven macros?**

A list-driven macro iterates over columns and generally applies the same transformation to each. A dictionary-driven macro associates each column with its own configuration or transformation.

**Q3. What does `adapter.dispatch()` do?**

It selects a macro implementation based on the active database adapter, allowing different SQL implementations behind a common interface.

**Q4. Does `adapter.dispatch()` automatically convert PostgreSQL SQL into Snowflake SQL?**

No. Developers must provide the appropriate database-specific implementations.

**Q5. What is the purpose of the `default__` implementation?**

It provides a fallback implementation when no adapter-specific implementation is selected. It can also deliberately raise an error when an adapter is unsupported.

**Q6. When should you avoid creating a macro?**

When the transformation is simple, used only once, or becomes harder to understand because of excessive abstraction.

---

## 8. Day 13 Completion

**Topic:** Advanced dbt Macros & Reusable SQL Patterns

**Status:** Completed

Implemented and validated:
- List-driven multi-column standardization.
- Dictionary-driven column-specific transformations.
- Macro composition using existing Day 12 macros.
- Database-specific date difference implementation using `adapter.dispatch()`.
- Compilation and execution of all demonstration models.

**Outcome:** Learned how to design reusable, configurable SQL generation patterns and how to support database-specific logic through dbt adapter dispatching.