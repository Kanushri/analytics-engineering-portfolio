| Day | Topic                       | Status | What was completed                                                                                                        |
| --- | --------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------- |
| 1   | Window Functions            | ✅     | Revenue movement practice                                                                                                 |
| 2   | Cohorts & MRR Logic         | ✅     | Built customer-month lifecycle model                                                                                      |
| 3   | Git & GitHub Workflow       | ✅     | Feature branch → commit → push → PR → review → merge → sync main                                                          |
| 4   | Dimensional Data Modeling   | ✅     | Facts, dimensions, grain, SCD, fact types, normalization, star schema                                                     |
| 5   | dbt Foundations             | ✅     | Sources → staging → intermediate → marts, `source()` vs `ref()`, materializations, testing, dbt workflow                  |
| 6   | dbt Incremental Models      | ✅     | Built incremental model, tested new records and updates, `is_incremental()`, `unique_key`, incremental filter limitations |
| 7   | dbt Data Quality & Testing  | ✅     | Built-in tests, custom SQL test, relationship testing, intentional failures/debugging, business rules                    |
| 8   | dbt Documentation & Lineage | ✅     | Model and column descriptions, grain, YAML documentation, documentation generation, lineage DAG                         |
| 9   | dbt Seeds & Reference Data  | ✅     | Created CSV seed, loaded into PostgreSQL, built `dim_country` using `ref()`, added documentation and 8 data-quality tests, verified lineage DAG |
| 10  | dbt Snapshots & SCD Type 2 | ✅ | Created subscription snapshot using check strategy, configured unique_key and check_cols, captured plan/price and status changes, preserved historical versions, queried current and historical records, validated 6 total versions (4 current, 2 historical) |