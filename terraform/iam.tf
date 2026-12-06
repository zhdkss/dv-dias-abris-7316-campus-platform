# No service account keys are created anywhere. Nodes use their attached
# service account; pods use Workload Identity (a Kubernetes service account is
# allowed to act as one Google service account).

resource "google_service_account" "nodes" {
  account_id   = "${local.prefix}-nodes"
  display_name = "GKE nodes"

  depends_on = [google_project_service.apis]
}

resource "google_project_iam_member" "nodes" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.nodes.email}"
}

resource "google_service_account" "workload" {
  for_each = local.ksa

  account_id   = "${local.prefix}-${replace(each.key, "_", "-")}"
  display_name = "Pods: ${each.value}"

  depends_on = [google_project_service.apis]
}

resource "google_service_account_iam_member" "workload_identity" {
  for_each = local.ksa

  service_account_id = google_service_account.workload[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "serviceAccount:${var.project_id}.svc.id.goog[${each.value}]"

  depends_on = [google_container_cluster.main]
}

# What each workload may do, as narrowly as possible.

# Backups: write and read objects in the backup bucket only.
resource "google_storage_bucket_iam_member" "backup" {
  bucket = google_storage_bucket.backups.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.workload["backup"].email}"
}

# App: attachments in the files bucket only.
resource "google_storage_bucket_iam_member" "app_files" {
  bucket = google_storage_bucket.files.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.workload["app"].email}"
}

# External Secrets Operator: read the project's secrets.
resource "google_secret_manager_secret_iam_member" "eso" {
  for_each = google_secret_manager_secret.secrets

  secret_id = each.value.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.workload["eso"].email}"
}

# Fluent Bit: write pod logs to Cloud Logging.
resource "google_project_iam_member" "fluent_bit" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.workload["fluent_bit"].email}"
}
