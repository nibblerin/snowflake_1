resource "snowflake_schema" "security" {
  database = snowflake_database.dwh.name
  name     = "SECURITY"
  comment  = "Isolated schema for RLS policies and access mapping tables"
}

resource "snowflake_table" "rls_role_continent_map" {
  database = snowflake_database.dwh.name
  schema   = snowflake_schema.security.name
  name     = "RLS_ROLE_CONTINENT_MAP"
  comment  = "Mapping of Snowflake roles to allowed flight continents"

  column {
    name = "ROLE_NAME"
    type = "VARCHAR(100)"
  }

  column {
    name = "CONTINENT_CODE"
    type = "VARCHAR(10)"
  }
}

resource "snowflake_row_access_policy" "flight_continent" {
  database = snowflake_database.dwh.name
  schema   = snowflake_schema.security.name
  name     = "RAP_FLIGHT_CONTINENT"
  comment  = "Filters flights based on role-to-continent mapping"

  argument {
    name = "DEPARTURE_CONTINENT_CODE"
    type = "VARCHAR"
  }

  body = templatefile("${path.module}/snowflake/security/rap_flight_continent.sql", {
    db_name         = snowflake_database.dwh.name
    security_schema = snowflake_schema.security.name
  })

  depends_on = [
    snowflake_table.rls_role_continent_map
  ]
}

resource "snowflake_view" "secure_flight" {
  count     = var.create_secure_view ? 1 : 0
  database  = snowflake_database.dwh.name
  schema    = snowflake_schema.layers["GOLD"].name
  name      = "V_SECURE_FLIGHT"
  is_secure = "true"

  statement = templatefile("${path.module}/snowflake/security/v_secure_flight.sql", {
    db_name = snowflake_database.dwh.name
  })

  row_access_policy {
    policy_name = snowflake_row_access_policy.flight_continent.fully_qualified_name
    on          = ["DEPARTURE_CONTINENT_CODE"]
  }
}

resource "snowflake_grant_privileges_to_account_role" "secure_flight_select" {
  for_each = var.create_secure_view ? toset(var.analyst_roles) : toset([])

  privileges        = ["SELECT"]
  account_role_name = each.value
  on_schema_object {
    object_type = "VIEW"
    object_name = snowflake_view.secure_flight[0].fully_qualified_name
  }
}