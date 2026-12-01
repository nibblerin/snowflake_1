USE ROLE DWH_ETL; USE WAREHOUSE ETL_WH; USE DATABASE DWH_DB;

CREATE TABLE IF NOT EXISTS SILVER.DATA_CLEAN (
  flight_bk                 STRING PRIMARY KEY,   -- MD5(passenger_id, departure_date, departure_airport_name, arrival_airport_code)
  passenger_id              STRING,
  first_name                STRING,
  last_name                 STRING,
  gender                    STRING,
  age                       NUMBER(3,0),
  nationality               STRING,
  departure_airport_name    STRING,
  departure_country_code    STRING,
  departure_country_name    STRING,
  departure_continent_code  STRING,
  departure_continent_name  STRING,
  departure_date            DATE,
  arrival_airport_code      STRING,
  pilot_name                STRING,
  flight_status             STRING,
  ticket_type               STRING,
  passenger_status          STRING,
  updated_at                TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

CREATE STREAM IF NOT EXISTS SILVER.STR_DATA_CLEAN ON TABLE SILVER.DATA_CLEAN;

CREATE TABLE IF NOT EXISTS SILVER.DATA_REJECTED (
  rejected_at        TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
  reject_reason      STRING,
  passenger_id       STRING,
  departure_date     STRING,
  airport_name       STRING,
  arrival_airport    STRING,
  _file_name         STRING,
  _source_row_number NUMBER,
  _loaded_at         TIMESTAMP_NTZ,
  raw_row            VARIANT);