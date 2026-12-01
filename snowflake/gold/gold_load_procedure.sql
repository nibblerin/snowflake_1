USE ROLE DWH_ETL; USE WAREHOUSE ETL_WH; USE DATABASE DWH_DB;

CREATE OR REPLACE PROCEDURE GOLD.SP_LOAD_GOLD()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
  dd_ins NUMBER DEFAULT 0;
  dp_ins NUMBER DEFAULT 0;  dp_upd NUMBER DEFAULT 0;
  da_ins NUMBER DEFAULT 0;  da_upd NUMBER DEFAULT 0;
  f_ins  NUMBER DEFAULT 0;  f_upd  NUMBER DEFAULT 0;
BEGIN
  BEGIN TRANSACTION;

  -- 1) DIM_DATE (saw it's a prod practice)
  MERGE INTO GOLD.DIM_DATE d
  USING (
    SELECT DISTINCT departure_date AS full_date
    FROM SILVER.STR_DATA_CLEAN
    WHERE METADATA$ACTION = 'INSERT' AND departure_date IS NOT NULL
  ) s
  ON d.full_date = s.full_date
  WHEN NOT MATCHED THEN INSERT
    (date_key, full_date, cal_year, cal_quarter, cal_month, month_name, year_month,
     day_of_month, day_of_week, day_name, week_of_year, is_weekend)
  VALUES
    (TO_NUMBER(TO_CHAR(s.full_date, 'YYYYMMDD')), s.full_date, YEAR(s.full_date),
     QUARTER(s.full_date), MONTH(s.full_date), MONTHNAME(s.full_date),
     TO_CHAR(s.full_date, 'YYYY-MM'), DAY(s.full_date), DAYOFWEEKISO(s.full_date),
     DAYNAME(s.full_date), WEEKISO(s.full_date),
     IFF(DAYOFWEEKISO(s.full_date) >= 6, TRUE, FALSE));
  SELECT "number of rows inserted" INTO :dd_ins FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  -- 2) DIM_PASSENGER (SCD1) - it's huge as all passengers are unique, but i made it seperate for the probable data compliance
  MERGE INTO GOLD.DIM_PASSENGER d
  USING (
    SELECT passenger_id, first_name, last_name,
           TRIM(COALESCE(first_name, '') || ' ' || COALESCE(last_name, '')) AS full_name,
           gender, age,
           CASE WHEN age IS NULL THEN 'UNKNOWN' WHEN age < 18 THEN '0-17'
                WHEN age < 35 THEN '18-34' WHEN age < 60 THEN '35-59' ELSE '60+' END AS age_group,
           nationality
    FROM SILVER.STR_DATA_CLEAN
    WHERE METADATA$ACTION = 'INSERT'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY passenger_id ORDER BY updated_at DESC) = 1
  ) s
  ON d.passenger_id = s.passenger_id
  WHEN MATCHED AND HASH(d.first_name, d.last_name, d.gender, d.age, d.age_group, d.nationality)
                <> HASH(s.first_name, s.last_name, s.gender, s.age, s.age_group, s.nationality)
    THEN UPDATE SET first_name = s.first_name, last_name = s.last_name, full_name = s.full_name,
                    gender = s.gender, age = s.age, age_group = s.age_group,
                    nationality = s.nationality
  WHEN NOT MATCHED THEN INSERT
    (passenger_id, first_name, last_name, full_name, gender, age, age_group, nationality)
    VALUES (s.passenger_id, s.first_name, s.last_name, s.full_name, s.gender, s.age,
            s.age_group, s.nationality);
  SELECT "number of rows inserted", "number of rows updated"
    INTO :dp_ins, :dp_upd FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  MERGE INTO GOLD.DIM_DEPARTURE_AIRPORT d
  USING (
    SELECT departure_airport_name   AS airport_name,
           departure_country_code   AS country_code,
           departure_country_name   AS country_name,
           departure_continent_code AS continent_code,
           departure_continent_name AS continent_name
    FROM SILVER.STR_DATA_CLEAN
    WHERE METADATA$ACTION = 'INSERT' AND departure_airport_name IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (
      PARTITION BY departure_airport_name, COALESCE(departure_country_code, ''),
                   COALESCE(departure_continent_code, '')
      ORDER BY updated_at DESC) = 1
  ) s
  ON d.airport_name = s.airport_name
     AND EQUAL_NULL(d.country_code, s.country_code)
     AND EQUAL_NULL(d.continent_code, s.continent_code)
  WHEN MATCHED AND HASH(d.country_name, d.continent_name) <> HASH(s.country_name, s.continent_name)
    THEN UPDATE SET country_name = s.country_name, continent_name = s.continent_name
  WHEN NOT MATCHED THEN INSERT
    (airport_name, country_code, country_name, continent_code, continent_name)
    VALUES (s.airport_name, s.country_code, s.country_name, s.continent_code, s.continent_name);
  SELECT "number of rows inserted", "number of rows updated"
    INTO :da_ins, :da_upd FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  -- 4) FACT_FLIGHT
  MERGE INTO GOLD.FACT_FLIGHT f
  USING (
    SELECT c.flight_bk,
           dd.date_key,
           COALESCE(dp.passenger_key, -1)   AS passenger_key,
           COALESCE(da.airport_key, -1)     AS departure_airport_key,
           COALESCE(da.continent_code, '--') AS departure_continent_code,
           c.arrival_airport_code, c.pilot_name,
           c.ticket_type, c.flight_status, c.passenger_status,
           IFF(UPPER(c.flight_status) = 'ON TIME', 1, 0)   AS is_on_time,
           IFF(UPPER(c.flight_status) = 'DELAYED', 1, 0)   AS is_delayed,
           IFF(UPPER(c.flight_status) = 'CANCELLED', 1, 0) AS is_cancelled
    FROM SILVER.STR_DATA_CLEAN c
    JOIN GOLD.DIM_DATE dd ON dd.full_date = c.departure_date
    LEFT JOIN GOLD.DIM_PASSENGER dp ON dp.passenger_id = c.passenger_id
    LEFT JOIN GOLD.DIM_DEPARTURE_AIRPORT   da ON da.airport_name = c.departure_airport_name
                                   AND EQUAL_NULL(da.country_code, c.departure_country_code)
                                   AND EQUAL_NULL(da.continent_code, c.departure_continent_code)
    WHERE c.METADATA$ACTION = 'INSERT'
    QUALIFY ROW_NUMBER() OVER (PARTITION BY c.flight_bk ORDER BY c.updated_at DESC) = 1
  ) src
  ON f.flight_bk = src.flight_bk
  WHEN MATCHED AND HASH(f.date_key, f.passenger_key, f.departure_airport_key, f.departure_continent_code,
                        f.arrival_airport_code, f.pilot_name, f.ticket_type, f.flight_status,
                        f.passenger_status)
                <> HASH(src.date_key, src.passenger_key, src.departure_airport_key, src.departure_continent_code,
                        src.arrival_airport_code, src.pilot_name, src.ticket_type, src.flight_status,
                        src.passenger_status)
    THEN UPDATE SET
      date_key = src.date_key, passenger_key = src.passenger_key,
      departure_airport_key = src.departure_airport_key,
      departure_continent_code = src.departure_continent_code,
      arrival_airport_code = src.arrival_airport_code, pilot_name = src.pilot_name,
      ticket_type = src.ticket_type, flight_status = src.flight_status,
      passenger_status = src.passenger_status,
      is_on_time = src.is_on_time, is_delayed = src.is_delayed, is_cancelled = src.is_cancelled,
      updated_at = CURRENT_TIMESTAMP()
  WHEN NOT MATCHED THEN INSERT
    (flight_bk, date_key, passenger_key, departure_airport_key, departure_continent_code,
     arrival_airport_code, pilot_name, ticket_type, flight_status, passenger_status,
     ticket_cnt, is_on_time, is_delayed, is_cancelled)
    VALUES
    (src.flight_bk, src.date_key, src.passenger_key, src.departure_airport_key,
     src.departure_continent_code, src.arrival_airport_code, src.pilot_name, src.ticket_type,
     src.flight_status, src.passenger_status, 1, src.is_on_time, src.is_delayed, src.is_cancelled);
  SELECT "number of rows inserted", "number of rows updated"
    INTO :f_ins, :f_upd FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

  -- аудит в той же транзакции
  CALL AUDIT.SP_LOG('GOLD', 'SP_LOAD_GOLD', 'GOLD.DIM_DATE',      :dd_ins, 0,       'SUCCESS', NULL);
  CALL AUDIT.SP_LOG('GOLD', 'SP_LOAD_GOLD', 'GOLD.DIM_PASSENGER', :dp_ins, :dp_upd, 'SUCCESS', NULL);
  CALL AUDIT.SP_LOG('GOLD', 'SP_LOAD_GOLD', 'GOLD.DIM_DEPARTURE_AIRPORT',   :da_ins, :da_upd, 'SUCCESS', NULL);
  CALL AUDIT.SP_LOG('GOLD', 'SP_LOAD_GOLD', 'GOLD.FACT_FLIGHT',   :f_ins,  :f_upd,  'SUCCESS', NULL);

  COMMIT;

  RETURN 'date ins=' || dd_ins || '; passenger ins=' || dp_ins || ' upd=' || dp_upd ||
         '; airport ins=' || da_ins || ' upd=' || da_upd ||
         '; fact ins=' || f_ins || ' upd=' || f_upd;
EXCEPTION
  WHEN OTHER THEN
    ROLLBACK;
    CALL AUDIT.SP_LOG('GOLD', 'SP_LOAD_GOLD', 'GOLD.*', 0, 0, 'FAILED', :SQLERRM);
    RAISE;
END;
$$;