EXISTS (
  SELECT 1
  FROM ${db_name}.${security_schema}.RLS_ROLE_CONTINENT_MAP AS m
  WHERE IS_ROLE_IN_SESSION(UPPER(m.ROLE_NAME)) --i read that it's used in real projects so i used it instead of CURRENT_ROLE()
    AND (
      m.CONTINENT_CODE = '*'
      OR m.CONTINENT_CODE = DEPARTURE_CONTINENT_CODE
    )
)
