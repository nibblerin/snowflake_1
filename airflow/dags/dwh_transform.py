
from datetime import datetime, timedelta

from airflow.sdk import dag
from airflow.providers.common.sql.operators.sql import SQLExecuteQueryOperator
from airflow.providers.common.sql.sensors.sql import SqlSensor


CONN = "snowflake_airport"


@dag(
    dag_id="dwh_transform",
    start_date=datetime(2026, 11, 27),
    schedule="*/35 * * * *",
    catchup=False,
    max_active_runs=1,
    default_args={
        "retries": 2,
        "retry_delay": timedelta(minutes=2),
    },
    tags=["snowflake", "silver", "gold", "transformation"],
)
def dwh_transform():

    wait_for_bronze = SqlSensor(
        task_id="wait_for_bronze_stream",
        conn_id=CONN,
        sql="""
            SELECT SYSTEM$STREAM_HAS_DATA(
                'DWH_DB.BRONZE.STR_DATA_RAW'
            )
        """,
        mode="reschedule",
        poke_interval=30,
        timeout=300,
        soft_fail=True,
    )

    silver = SQLExecuteQueryOperator(
        task_id="silver_load",
        conn_id=CONN,
        sql="CALL DWH_DB.SILVER.SP_LOAD_SILVER()",
        autocommit=True,
    )

    wait_for_silver = SqlSensor(
        task_id="wait_for_silver_stream",
        conn_id=CONN,
        sql="""
            SELECT SYSTEM$STREAM_HAS_DATA(
                'DWH_DB.SILVER.STR_DATA_CLEAN'
            )
        """,
        mode="reschedule",
        poke_interval=30,
        timeout=300,
        soft_fail=True,
    )

    gold = SQLExecuteQueryOperator(
        task_id="gold_load",
        conn_id=CONN,
        sql="CALL DWH_DB.GOLD.SP_LOAD_GOLD()",
        autocommit=True,
    )

    wait_for_bronze >> silver >> wait_for_silver >> gold


dwh_transform()
