USE ROLE DWH_ETL; USE WAREHOUSE ETL_WH; USE DATABASE DWH_DB;

CREATE OR REPLACE FUNCTION SILVER.F_REJECT_REASON(
    P_PASSENGER_ID STRING, P_DEPARTURE_DATE STRING,
    P_AIRPORT_NAME STRING, P_ARRIVAL_AIRPORT STRING)
RETURNS STRING
AS
$$
  NULLIF(ARRAY_TO_STRING(ARRAY_CONSTRUCT_COMPACT(
    IFF(NULLIF(TRIM(P_PASSENGER_ID), '') IS NULL, 'empty_passenger_id', NULL),
    IFF(COALESCE(TRY_TO_DATE(TRIM(P_DEPARTURE_DATE), 'MM/DD/YYYY'),
                 TRY_TO_DATE(TRIM(P_DEPARTURE_DATE), 'YYYY-MM-DD')) IS NULL,
        'bad_departure_date', NULL),
    IFF(NULLIF(TRIM(P_AIRPORT_NAME), '') IS NULL, 'empty_airport_name', NULL),
    IFF(NULLIF(TRIM(P_ARRIVAL_AIRPORT), '') IS NULL, 'empty_arrival_airport', NULL)
  ), ','), '')
$$;

USE ROLE DWH_ETL; USE WAREHOUSE ETL_WH; USE DATABASE DWH_DB;

CREATE OR REPLACE PROCEDURE SILVER.SP_LOAD_SILVER()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
  v_rej NUMBER DEFAULT 0;
  v_ins NUMBER DEFAULT 0;
  v_upd NUMBER DEFAULT 0;
BEGIN
  BEGIN TRANSACTION;

  INSERT INTO SILVER.DATA_REJECTED
    (reject_reason, passenger_id, departure_date, airport_name, arrival_airport,
     _file_name, _source_row_number, _loaded_at, raw_row)
  SELECT
    SILVER.F_REJECT_REASON(s.passenger_id, s.departure_date, s.airport_name, s.arrival_airport),
    s.passenger_id, s.departure_date, s.airport_name, s.arrival_airport,
    s._file_name, s._source_row_number, s._loaded_at,
    OBJECT_CONSTRUCT_KEEP_NULL(*)
  FROM BRONZE.STR_DATA_RAW s
  WHERE SILVER.F_REJECT_REASON(s.passenger_id, s.departure_date,
                               s.airport_name, s.arrival_airport) IS NOT NULL;
  SELECT "number of rows inserted" INTO :v_rej FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  MERGE INTO SILVER.DATA_CLEAN t
  USING (
    WITH c AS (
      SELECT
        NULLIF(TRIM(s.passenger_id), '')                       AS passenger_id,
        NULLIF(INITCAP(TRIM(s.first_name)), '')                AS first_name,
        NULLIF(INITCAP(TRIM(s.last_name)), '')                 AS last_name,
        NULLIF(UPPER(TRIM(s.gender)), '')                      AS gender,
        IFF(TRY_TO_NUMBER(TRIM(s.age)) BETWEEN 0 AND 120,
            TRY_TO_NUMBER(TRIM(s.age)), NULL)                  AS age,
        NULLIF(INITCAP(TRIM(s.nationality)), '')               AS nationality,
        NULLIF(INITCAP(TRIM(s.airport_name)), '')              AS departure_airport_name,
        NULLIF(UPPER(TRIM(s.airport_country_code)), '')        AS departure_country_code,
        NULLIF(INITCAP(TRIM(s.country_name)), '')              AS departure_country_name,
        NULLIF(UPPER(TRIM(s.airport_continent)), '')           AS departure_continent_code,
        NULLIF(INITCAP(TRIM(s.continents)), '')                AS departure_continent_name,
        COALESCE(TRY_TO_DATE(TRIM(s.departure_date), 'MM/DD/YYYY'),
                 TRY_TO_DATE(TRIM(s.departure_date), 'YYYY-MM-DD')) AS departure_date,
        NULLIF(UPPER(TRIM(s.arrival_airport)), '')             AS arrival_airport_code,
        NULLIF(INITCAP(TRIM(s.pilot_name)), '')                AS pilot_name,
        NULLIF(INITCAP(TRIM(s.flight_status)), '')             AS flight_status,
        NULLIF(INITCAP(TRIM(s.ticket_type)), '')               AS ticket_type,
        NULLIF(INITCAP(TRIM(s.passenger_status)), '')          AS passenger_status,
        s._loaded_at, s._file_name, s._source_row_number
      FROM BRONZE.STR_DATA_RAW s
      WHERE SILVER.F_REJECT_REASON(s.passenger_id, s.departure_date,
                                   s.airport_name, s.arrival_airport) IS NULL
    ),
    k AS (
      SELECT c.*,
             MD5(CONCAT_WS('|',
               COALESCE(passenger_id, ''),
               COALESCE(TO_VARCHAR(departure_date), ''),
               COALESCE(UPPER(departure_airport_name), ''),
               COALESCE(arrival_airport_code, ''))) AS flight_bk
      FROM c
    )
    SELECT * FROM k
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY flight_bk
      ORDER BY _loaded_at DESC, _file_name DESC, _source_row_number DESC NULLS LAST) = 1
  ) src
  ON t.flight_bk = src.flight_bk
  WHEN MATCHED AND HASH(t.first_name, t.last_name, t.gender, t.age, t.nationality,
                        t.departure_airport_name, t.departure_country_code, t.departure_country_name,
                        t.departure_continent_code, t.departure_continent_name,
                        t.arrival_airport_code, t.pilot_name, t.flight_status,
                        t.ticket_type, t.passenger_status)
                <> HASH(src.first_name, src.last_name, src.gender, src.age, src.nationality,
                        src.departure_airport_name, src.departure_country_code, src.departure_country_name,
                        src.departure_continent_code, src.departure_continent_name,
                        src.arrival_airport_code, src.pilot_name, src.flight_status,
                        src.ticket_type, src.passenger_status)
    THEN UPDATE SET
      passenger_id = src.passenger_id, first_name = src.first_name, last_name = src.last_name,
      gender = src.gender, age = src.age, nationality = src.nationality,
      departure_airport_name = src.departure_airport_name,
      departure_country_code = src.departure_country_code,
      departure_country_name = src.departure_country_name,
      departure_continent_code = src.departure_continent_code,
      departure_continent_name = src.departure_continent_name,
      departure_date = src.departure_date, arrival_airport_code = src.arrival_airport_code,
      pilot_name = src.pilot_name, flight_status = src.flight_status,
      ticket_type = src.ticket_type, passenger_status = src.passenger_status,
      updated_at = CURRENT_TIMESTAMP()
  WHEN NOT MATCHED THEN INSERT
    (flight_bk, passenger_id, first_name, last_name, gender, age, nationality,
     departure_airport_name, departure_country_code, departure_country_name,
     departure_continent_code, departure_continent_name,
     departure_date, arrival_airport_code, pilot_name, flight_status, ticket_type, passenger_status)
    VALUES
    (src.flight_bk, src.passenger_id, src.first_name, src.last_name, src.gender, src.age, src.nationality,
     src.departure_airport_name, src.departure_country_code, src.departure_country_name,
     src.departure_continent_code, src.departure_continent_name,
     src.departure_date, src.arrival_airport_code, src.pilot_name, src.flight_status,
     src.ticket_type, src.passenger_status);
  SELECT "number of rows inserted", "number of rows updated"
    INTO :v_ins, :v_upd FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  CALL AUDIT.SP_LOG('SILVER', 'SP_LOAD_SILVER', 'SILVER.DATA_CLEAN',    :v_ins, :v_upd, 'SUCCESS', NULL);
  CALL AUDIT.SP_LOG('SILVER', 'SP_LOAD_SILVER', 'SILVER.DATA_REJECTED', :v_rej, 0,      'SUCCESS', NULL);

  COMMIT;

  RETURN 'clean ins=' || v_ins || ' upd=' || v_upd || '; rejected=' || v_rej;
EXCEPTION
  WHEN OTHER THEN
    ROLLBACK;
    CALL AUDIT.SP_LOG('SILVER', 'SP_LOAD_SILVER', 'SILVER.*', 0, 0, 'FAILED', :SQLERRM);
    RAISE;
END;
$$;