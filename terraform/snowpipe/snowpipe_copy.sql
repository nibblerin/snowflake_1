COPY INTO ${snowflake_database}.${snowflake_raw_schema}.${raw_table}
(
    passenger_id,
    first_name,
    last_name,
    gender,
    age,
    nationality,
    airport_name,
    airport_country_code,
    country_name,
    airport_continent,
    continents,
    departure_date,
    arrival_airport,
    pilot_name,
    flight_status,
    ticket_type,
    passenger_status,
    _file_name,
    _load_method,
    _source_row_number
)
FROM (
    SELECT
        $2, $3, $4, $5, $6, $7, $8, $9, $10,
        $11, $12, $13, $14, $15, $16, $17, $18,
        METADATA$FILENAME,
        'SNOWPIPE',
        METADATA$FILE_ROW_NUMBER
    FROM @${snowflake_database}.${snowflake_raw_schema}.GCS_PIPE_LANDING
);