
from datetime import datetime

from airflow.sdk import DAG
from airflow.providers.common.sql.operators.sql import SQLExecuteQueryOperator


CONN = "snowflake_airport"

SQL_DIR = "/opt/airflow/sql"

SETUP_FILES = [
    "audit/audit.sql",
    "security/mapping_seed.sql",
    "bronze/bronze.sql",
    "bronze/bronze_load_procedure.sql",
    "silver/silver.sql",
    "silver/silver_load_procedure.sql",
    "gold/gold.sql",
    "gold/gold_load_procedure.sql",
]


with DAG(
    dag_id="dwh_setup",
    start_date=datetime(2026, 1, 1),
    schedule=None,
    catchup=False,
    max_active_runs=1,
    template_searchpath=[SQL_DIR],
    tags=["snowflake", "dwh", "setup"],
) as dag:

    previous_task = None

    for filename in SETUP_FILES:
        task_name = (
            filename
            .replace("/", "_")
            .replace(".sql", "")
        )

        task = SQLExecuteQueryOperator(
            task_id=f"setup_{task_name}",
            conn_id=CONN,
            sql=filename,
            autocommit=True,
            split_statements=True,
        )

        if previous_task is not None:
            previous_task >> task

        previous_task = task
