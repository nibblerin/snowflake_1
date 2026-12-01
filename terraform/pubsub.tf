resource "google_project_service" "pubsub" {
  count              = var.enable_snowpipe ? 1 : 0
  service            = "pubsub.googleapis.com"
  disable_on_destroy = false
}

resource "google_pubsub_topic" "gcs_events" {
  count      = var.enable_snowpipe ? 1 : 0
  name       = "snowpipe-gcs-events"
  depends_on = [google_project_service.pubsub]
}

resource "google_pubsub_subscription" "snowpipe" {
  count = var.enable_snowpipe ? 1 : 0
  name  = "snowpipe-gcs-sub"
  topic = google_pubsub_topic.gcs_events[0].id
}

data "google_storage_project_service_account" "gcs" {}

resource "google_pubsub_topic_iam_member" "gcs_publisher" {
  count  = var.enable_snowpipe ? 1 : 0
  topic  = google_pubsub_topic.gcs_events[0].id
  role   = "roles/pubsub.publisher"
  member = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}

# Уведомление только для префикса stream/: файлы в batch/ Snowpipe не увидит
resource "google_storage_notification" "bucket_to_topic" {
  count              = var.enable_snowpipe ? 1 : 0
  bucket             = google_storage_bucket.landing.name
  topic              = google_pubsub_topic.gcs_events[0].id
  payload_format     = "JSON_API_V1"
  event_types        = ["OBJECT_FINALIZE"]
  object_name_prefix = "stream/"

  depends_on = [google_pubsub_topic_iam_member.gcs_publisher]
}