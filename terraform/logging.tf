# Retention of the logs that Fluent Bit sends to Cloud Logging.
resource "google_logging_project_bucket_config" "default" {
  project        = var.project_id
  location       = "global"
  bucket_id      = "_Default"
  retention_days = 30

  depends_on = [google_project_service.apis]
}
