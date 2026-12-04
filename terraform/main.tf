resource "google_project_service" "storage" {
  service            = "storage.googleapis.com"
  disable_on_destroy = false
}

resource "google_storage_bucket" "landing" {
  name                        = var.bucket_name
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true

  depends_on = [google_project_service.storage]
}

resource "google_storage_bucket_object" "dataset" {
  count  = var.upload_dataset ? 1 : 0
  name   = "batch/${basename(var.dataset_path)}"
  bucket = google_storage_bucket.landing.name
  source = var.dataset_path
}


resource "snowflake_storage_integration_gcs" "gcs" {
  provider = snowflake.accountadmin
  name     = "GCS_STORAGE_INTEGRATION"
  enabled  = true
  storage_allowed_locations = [
    "gcs://${google_storage_bucket.landing.name}/"
  ]
}

locals {
  snowflake_storage_sa = snowflake_storage_integration_gcs.gcs.describe_output[0].service_account
}


resource "google_storage_bucket_iam_member" "sf_object_viewer" {
  bucket = google_storage_bucket.landing.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${local.snowflake_storage_sa}"
}

resource "google_storage_bucket_iam_member" "sf_bucket_reader" {
  bucket = google_storage_bucket.landing.name
  role   = "roles/storage.legacyBucketReader"
  member = "serviceAccount:${local.snowflake_storage_sa}"
}

resource "local_file" "airflow_env" {
  filename = "${path.module}/../airflow/.env"

  content = <<-EOT
AIRFLOW_VAR_GCS_BUCKET_NAME=${var.bucket_name}
EOT
}