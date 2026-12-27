SELECT
    '{{ env_var("DBT_TARGET_ENV", "development") }}'
        AS environment_name