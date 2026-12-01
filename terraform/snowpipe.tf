resource "snowflake_notification_integration" "gcs_pubsub" {
  provider                     = snowflake.accountadmin
  count                        = var.enable_snowpipe ? 1 : 0
  name                         = "GCS_NOTIF_INT"
  enabled                      = true
  notification_provider        = "GCP_PUBSUB"
  gcp_pubsub_subscription_name = google_pubsub_subscription.snowpipe[0].id
}

locals {
  snowflake_notif_sa = one(snowflake_notification_integration.gcs_pubsub[*].gcp_pubsub_service_account)
}

resource "google_pubsub_subscription_iam_member" "sf_subscriber" {
  count        = var.enable_snowpipe ? 1 : 0
  subscription = google_pubsub_subscription.snowpipe[0].name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:${local.snowflake_notif_sa}"
}

resource "google_pubsub_subscription_iam_member" "sf_viewer" {
  count        = var.enable_snowpipe ? 1 : 0
  subscription = google_pubsub_subscription.snowpipe[0].name
  role         = "roles/pubsub.viewer"
  member       = "serviceAccount:${local.snowflake_notif_sa}"
}

resource "google_project_iam_member" "sf_monitoring" {
  count   = var.enable_snowpipe ? 1 : 0
  project = var.project_id
  role    = "roles/monitoring.viewer"
  member  = "serviceAccount:${local.snowflake_notif_sa}"
}

resource "snowflake_pipe" "passengers" {
  count       = (var.enable_snowpipe && var.create_pipe) ? 1 : 0
  database    = var.snowflake_database
  schema      = var.snowflake_raw_schema
  name        = "PIPE_PASSENGERS"
  auto_ingest = true
  integration = snowflake_notification_integration.gcs_pubsub[0].name

copy_statement = templatefile(
  "${path.module}/snowpipe/snowpipe_copy.sql",
  {
    snowflake_database   = var.snowflake_database
    snowflake_raw_schema = var.snowflake_raw_schema
    raw_table            = var.raw_table
  }
)

  depends_on = [
    google_storage_notification.bucket_to_topic,
    google_pubsub_subscription_iam_member.sf_subscriber,
    google_pubsub_subscription_iam_member.sf_viewer,
    google_project_iam_member.sf_monitoring,
  ]
}