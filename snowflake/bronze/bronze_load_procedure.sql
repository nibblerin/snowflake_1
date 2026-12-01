
USE ROLE DWH_ETL;
USE WAREHOUSE ETL_WH;
USE DATABASE DWH_DB;

CREATE OR REPLACE PROCEDURE BRONZE.SP_LOAD_DATA(
    P_STAGE STRING,
    P_PATTERN STRING
)
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
    v_ins  NUMBER DEFAULT 0;
    v_copy   STRING;
BEGIN

v_copy := '
        COPY INTO BRONZE.DATA_RAW (
            passenger_id, first_name, last_name, gender, age,
            nationality, airport_name, airport_country_code, country_name,
            airport_continent, continents, departure_date, arrival_airport,
            pilot_name, flight_status, ticket_type, passenger_status,
            _file_name, _load_method, _source_row_number
        )
        FROM (
            SELECT
                $2, $3, $4, $5, $6, $7, $8, $9, $10,
                $11, $12, $13, $14, $15, $16, $17, $18,
                METADATA$FILENAME, ''BATCH'', METADATA$FILE_ROW_NUMBER
            FROM @' || P_STAGE || '
        )
        PATTERN = ''' || P_PATTERN || '''
    ';

    EXECUTE IMMEDIATE :v_copy;

    SELECT COALESCE(SUM(OBJECT_CONSTRUCT(*)['rows_loaded']::NUMBER), 0) INTO :v_ins
    FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

    CALL AUDIT.SP_LOG(
        'BRONZE', 'SP_LOAD_DATA', 'BRONZE.DATA_RAW',
        :v_ins, 0, 'SUCCESS', NULL
    );

    RETURN 'Loaded ' || v_ins || ' rows into BRONZE.DATA_RAW';

EXCEPTION
    WHEN OTHER THEN
        CALL AUDIT.SP_LOG(
            'BRONZE', 'SP_LOAD_DATA', 'BRONZE.DATA_RAW',
            0, 0, 'FAILED', :SQLERRM
        );
        RAISE;
END;
$$;
