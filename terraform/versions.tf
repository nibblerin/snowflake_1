terraform {
  required_version = ">= 1.16.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    snowflake = {
      source  = "snowflakedb/snowflake"
      version = "~> 2.24"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
}
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "snowflake" {
  organization_name = var.snowflake_org
  account_name      = var.snowflake_account
  user              = var.snowflake_user
  role              = var.snowflake_role
  authenticator     = "SNOWFLAKE_JWT"
  private_key       = file(var.snowflake_private_key_path)

  preview_features_enabled = [
    "snowflake_pipe_resource",
    "snowflake_table_resource"
  ]
}

provider "snowflake" {
  alias             = "accountadmin"
  organization_name = var.snowflake_org
  account_name      = var.snowflake_account
  user              = var.snowflake_user
  role              = var.snowflake_accountadmin_role
  authenticator     = "SNOWFLAKE_JWT"
  private_key       = file(var.snowflake_private_key_path)
    preview_features_enabled = [
    "snowflake_notification_integration_resource"
  ]
}