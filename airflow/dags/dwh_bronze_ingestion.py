from datetime import datetime, timedelta

from airflow.sdk import dag
from airflow.providers.common.sql.operators.sql import SQLExecuteQueryOperator

CONN = "snowflake_airport"


@dag(
    dag_id="dwh_bronze_ingestion",
    start_date=datetime(2026, 11, 27),
    schedule="*/30 * * * *",
    catchup=False,
    max_active_runs=1,
    default_args={
        "retries": 2,
        "retry_delay": timedelta(minutes=2),
    },
    tags=["snowflake", "bronze", "ingestion"],
)
def dwh_bronze_ingestion():

    check = SQLExecuteQueryOperator(
        task_id="check_connection",
        conn_id=CONN,
        sql="""
            SELECT CURRENT_USER(), CURRENT_ROLE(),
                   CURRENT_WAREHOUSE(), CURRENT_DATABASE()
        """,
        autocommit=True,
    )

    bronze_batch = SQLExecuteQueryOperator(
        task_id="bronze_batch_load",
        conn_id=CONN,
        sql="""
            CALL DWH_DB.BRONZE.SP_LOAD_DATA(
                'DWH_DB.BRONZE.GCS_LANDING',
                '.*[.]csv'
            )
        """,
        autocommit=True,
    )

    check >> bronze_batch


dwh_bronze_ingestion()