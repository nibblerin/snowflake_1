-- 1st querry
CREATE TABLE GOLD.FACT_FLIGHT_BEFORE_NEW_LOAD
CLONE GOLD.FACT_FLIGHT
BEFORE (STATEMENT => '01c8c1f8-0001-4ddb-0000-dc010003ab2e'); --can be stored somewhere alse and provided as a variable, i hardcoded it for now

--2nd querry (assume DROP TABLE GOLD.FACT_FLIGHT; was done before)
UNDROP TABLE GOLD.FACT_FLIGHT;
