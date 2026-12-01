USE ROLE DWH_ETL; USE WAREHOUSE ETL_WH; USE DATABASE DWH_DB;

CREATE TABLE IF NOT EXISTS GOLD.DIM_DATE (
  date_key      NUMBER(8,0) PRIMARY KEY,
  full_date     DATE,
  cal_year      NUMBER(4,0),
  cal_quarter   NUMBER(1,0),
  cal_month     NUMBER(2,0),
  month_name    STRING,
  year_month    STRING,
  day_of_month  NUMBER(2,0),
  day_of_week   NUMBER(1,0),
  day_name      STRING,
  week_of_year  NUMBER(2,0),
  is_weekend    BOOLEAN);

CREATE TABLE IF NOT EXISTS GOLD.DIM_PASSENGER (
  passenger_key NUMBER AUTOINCREMENT PRIMARY KEY,
  passenger_id  STRING,
  first_name    STRING, last_name STRING, full_name STRING,
  gender        STRING,
  age           NUMBER(3,0), age_group STRING,
  nationality   STRING);

CREATE TABLE IF NOT EXISTS GOLD.DIM_DEPARTURE_AIRPORT ( 
  airport_key    NUMBER AUTOINCREMENT PRIMARY KEY,
  airport_name   STRING,
  country_code   STRING,
  country_name   STRING,
  continent_code STRING,
  continent_name STRING);

CREATE TABLE IF NOT EXISTS GOLD.FACT_FLIGHT (
  flight_bk                STRING PRIMARY KEY,
  date_key                 NUMBER(8,0),
  passenger_key            NUMBER,
  departure_airport_key    NUMBER,
  departure_continent_code STRING,                 -- денормализовано для RLS
  arrival_airport_code     STRING,
  pilot_name               STRING,
  ticket_type              STRING,
  flight_status            STRING,
  passenger_status         STRING,
  ticket_cnt               NUMBER(1,0),
  is_on_time               NUMBER(1,0),
  is_delayed               NUMBER(1,0),
  is_cancelled             NUMBER(1,0),
  loaded_at                TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
  updated_at               TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP());

--  UNKNOWN
INSERT INTO GOLD.DIM_PASSENGER (passenger_key, passenger_id, first_name, last_name, full_name, gender, age, age_group, nationality)
SELECT -1, '-1', 'UNKNOWN', 'UNKNOWN', 'UNKNOWN', 'UNKNOWN', NULL, 'UNKNOWN', 'UNKNOWN'
WHERE NOT EXISTS (SELECT 1 FROM GOLD.DIM_PASSENGER WHERE passenger_key = -1);

INSERT INTO GOLD.DIM_DEPARTURE_AIRPORT (airport_key, airport_name, country_code, country_name, continent_code, continent_name)
SELECT -1, 'UNKNOWN', '--', 'UNKNOWN', '--', 'UNKNOWN'
WHERE NOT EXISTS (SELECT 1 FROM GOLD.DIM_DEPARTURE_AIRPORT WHERE airport_key = -1);