resource "snowflake_warehouse" "etl" {
  name                = "ETL_WH"
  warehouse_size      = "XSMALL"
  auto_suspend        = 60
  initially_suspended = true
}

resource "snowflake_database" "dwh" {
  name                        = var.snowflake_database
  data_retention_time_in_days = 7

  lifecycle {
    prevent_destroy = false 
  }
}
resource "snowflake_schema" "layers" {
  for_each     = toset(["BRONZE", "SILVER", "GOLD", "AUDIT"])
  database     = snowflake_database.dwh.name
  name         = each.key
  is_transient = false

}

resource "snowflake_grant_privileges_to_account_role" "sysadmin_create_role" {
  provider = snowflake.accountadmin

  account_role_name = var.snowflake_role
  privileges        = ["CREATE ROLE"]
  on_account        = true
}

resource "snowflake_account_role" "etl" {
  name = "DWH_ETL"

  depends_on = [
    snowflake_grant_privileges_to_account_role.sysadmin_create_role
  ]
}

resource "snowflake_account_role" "analyst" {
  for_each = toset(var.analyst_roles)

  name = each.value

  depends_on = [
    snowflake_grant_privileges_to_account_role.sysadmin_create_role
  ]
}

locals {
  all_role_names = concat(
    [snowflake_account_role.etl.name],
    [for r in snowflake_account_role.analyst : r.name]
  )
}

resource "snowflake_grant_account_role" "roles_to_sysadmin" {
  for_each = toset(local.all_role_names)

  role_name        = each.value
  parent_role_name = var.snowflake_role
}

resource "snowflake_grant_privileges_to_account_role" "warehouse_usage" {
  for_each          = toset(local.all_role_names)
  account_role_name = each.value
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "WAREHOUSE"
    object_name = snowflake_warehouse.etl.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "etl_database" {
  account_role_name = snowflake_account_role.etl.name
  all_privileges    = true
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.dwh.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "etl_schemas_existing" {
  account_role_name = snowflake_account_role.etl.name
  all_privileges    = true
  on_schema {
    all_schemas_in_database = snowflake_database.dwh.name
  }
  depends_on = [snowflake_schema.layers]
}

resource "snowflake_grant_privileges_to_account_role" "etl_schemas_future" {
  account_role_name = snowflake_account_role.etl.name
  all_privileges    = true
  on_schema {
    future_schemas_in_database = snowflake_database.dwh.name
  }
}

locals {
  etl_object_grants = {
    tables       = { type = "TABLES", all = true, privileges = [] }
    file_formats = { type = "FILE FORMATS", all = false, privileges = ["USAGE"] }
    stages       = { type = "STAGES", all = false, privileges = ["READ", "WRITE"] }
    procedures   = { type = "PROCEDURES", all = false, privileges = ["USAGE"] }
  }
}

resource "snowflake_grant_privileges_to_account_role" "etl_objects_existing" {
  for_each          = local.etl_object_grants
  account_role_name = snowflake_account_role.etl.name
  all_privileges    = each.value.all ? true : null
  privileges        = each.value.all ? null : each.value.privileges
  on_schema_object {
    all {
      object_type_plural = each.value.type
      in_database        = snowflake_database.dwh.name
    }
  }
  depends_on = [snowflake_schema.layers]
}

resource "snowflake_grant_privileges_to_account_role" "etl_objects_future" {
  for_each          = local.etl_object_grants
  account_role_name = snowflake_account_role.etl.name
  all_privileges    = each.value.all ? true : null
  privileges        = each.value.all ? null : each.value.privileges
  on_schema_object {
    future {
      object_type_plural = each.value.type
      in_database        = snowflake_database.dwh.name
    }
  }
}

resource "snowflake_grant_privileges_to_account_role" "etl_storage_integration" {
  provider          = snowflake.accountadmin
  account_role_name = snowflake_account_role.etl.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "INTEGRATION"
    object_name = snowflake_storage_integration_gcs.gcs.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "etl_notification_integration" {
  provider          = snowflake.accountadmin
  count             = var.enable_snowpipe ? 1 : 0
  account_role_name = snowflake_account_role.etl.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "INTEGRATION"
    object_name = snowflake_notification_integration.gcs_pubsub[0].name
  }
}

resource "snowflake_grant_privileges_to_account_role" "analyst_database" {
  for_each          = snowflake_account_role.analyst
  account_role_name = each.value.name
  privileges        = ["USAGE"]
  on_account_object {
    object_type = "DATABASE"
    object_name = snowflake_database.dwh.name
  }
}

resource "snowflake_grant_privileges_to_account_role" "analyst_gold_schema" {
  for_each          = snowflake_account_role.analyst
  account_role_name = each.value.name
  privileges        = ["USAGE"]
  on_schema {
    schema_name = "\"${snowflake_database.dwh.name}\".\"${snowflake_schema.layers["GOLD"].name}\""
  }
}
resource "snowflake_grant_account_role" "roles_to_user" {
  for_each  = toset(local.all_role_names)
  role_name = each.value
  user_name = var.snowflake_user
}
