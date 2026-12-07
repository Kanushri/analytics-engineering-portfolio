
# Day 9 – dbt Seeds

## 1. Objective

Learn how to use dbt Seeds to load small, static reference datasets into the data warehouse and make them available to downstream dbt models.

Practical implementation:

CSV file → dbt Seed → PostgreSQL table → dbt Dimension Model

## 2. What are dbt Seeds?

Seeds are CSV files stored inside a dbt project. dbt can load these files into database tables using the `dbt seed` command.

They are useful for small, relatively static reference datasets such as:

- Country code mappings
- Product categories
- Status mappings
- Business-defined classifications

Seeds are not recommended for large transactional datasets or frequently changing operational data.

### Seeds vs Sources

| Seeds | Sources |
|---|---|
| CSV files maintained in the dbt project | Existing warehouse tables |
| Loaded using `dbt seed` | Typically loaded by external ingestion processes |
| Version-controlled with the project | Data originates outside dbt |
| Referenced using `ref()` | Referenced using `source()` |

## 3. Implementation

### Step 1: Create the seed directory

From the dbt project directory:

```bash
mkdir -p seeds
touch seeds/country_codes.csv
```

### Step 2: Add the CSV data

File: `dbt_project/seeds/country_codes.csv`

```csv
country_code,country_name,region
IN,India,Asia
US,United States,North America
GB,United Kingdom,Europe
AU,Australia,Oceania
CA,Canada,North America
SG,Singapore,Asia
```

The first row contains column headers.

Columns:
- country_code: Two-letter country identifier.
- country_name: Full country name.
- region: Geographic region.

### Step 3: Load the seed

From the `dbt_project` directory:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main seed
```

dbt created:

`analytics.country_codes`

The initial CSV was missing its header row because it had accidentally been pasted starting from the second line.

This caused dbt to interpret the first data row as column names.

After correcting the CSV, the seed was reloaded using:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main seed --full-refresh
```

The corrected seed loaded successfully with 6 rows.

### Step 4: Verify the seed table

Executed in pgAdmin:

```sql
SELECT *
FROM analytics.country_codes;
```

Verified:
- Correct column names.
- Six country records.
- Expected country names and regions.

### Step 5: Create a dimension model

Created:

`dbt_project/models/marts/dim_country.sql`

```sql
SELECT
    country_code,
    country_name,
    region
FROM {{ ref('country_codes') }}
```

The `ref()` function references the seed and creates a dependency in the dbt DAG.

### Step 6: Build the model

From the `dbt_project` directory:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main run --select dim_country
```

Result: Successfully created `analytics.dim_country`.

Verified the table in pgAdmin:

```sql
SELECT *
FROM analytics.dim_country
ORDER BY country_code;
```

All six records were present.

## 4. Documentation and Data Quality

Updated the existing file:

`dbt_project/models/marts/schema.yml`

Added documentation for:
- `dim_country`
- Its three columns
- The country-code reference seed

Added tests to both the seed and model.

| Column | Tests |
|---|---|
| country_code | not_null, unique |
| country_name | not_null |
| region | not_null |

The seed configuration was added under the top-level `seeds:` section, while the dimension documentation was added under `models:`.

### Step 7: Validate project configuration

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main parse
```

Result: Completed without errors.

### Step 8: Run data-quality tests

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main test --select country_codes dim_country
```

Validation result:

- Total tests: 8
- Passed: 8
- Warnings: 0
- Errors: 0

All tests passed.

## 5. dbt Documentation and Lineage

Generated updated documentation:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main docs generate
```

Started the documentation website:

```bash
/opt/anaconda3/envs/dbt-postgres/bin/python -m dbt.cli.main docs serve
```

Verified the seed and dimension model in the documentation interface.

Expected lineage:

country_codes (seed)
        |
        v
dim_country (model)

This demonstrates how dbt tracks dependencies between seed files and downstream models.

## 6. Key Learnings

1. Seeds allow small reference datasets to be maintained as CSV files inside a dbt project.
2. `dbt seed` loads CSV files into warehouse tables.
3. `--full-refresh` recreates and reloads seed tables.
4. Seeds can be referenced using `ref()`, just like dbt models.
5. Seeds can have their own descriptions and data-quality tests.
6. Downstream models can transform seed data into analytics-ready dimensions.
7. dbt Docs includes seed dependencies in its lineage graph.

## 7. Commands Reference

| Command | Purpose |
|---|---|
| `dbt seed` | Load seed files |
| `dbt seed --full-refresh` | Recreate and reload seed tables |
| `dbt run --select dim_country` | Build the selected model |
| `dbt parse` | Validate project configuration |
| `dbt test --select country_codes dim_country` | Test seed and model |
| `dbt docs generate` | Generate documentation catalog |
| `dbt docs serve` | Serve documentation locally |

In this project, dbt commands were executed using the explicit dbt Core Python path to avoid the previously encountered dbt Fusion executable conflict.
