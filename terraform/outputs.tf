output "bucket_name" {
  value = google_storage_bucket.landing.name
}

output "snowflake_storage_service_account" {
  value       = local.snowflake_storage_sa
  description = "Service account Snowflake, которому выданы права на бакет"
}

output "pubsub_subscription" {
  value       = one(google_pubsub_subscription.snowpipe[*].id)
  description = "Подписка Pub/Sub (null, если enable_snowpipe = false)"
}

output "storage_integration_name" {
  value       = snowflake_storage_integration_gcs.gcs.name
  description = "Имя интеграции для CREATE STAGE ... STORAGE_INTEGRATION"
}

output "snowflake_notification_service_account" {
  value       = local.snowflake_notif_sa
  description = "Service account notification integration (null, если enable_snowpipe = false)"
}
