output "vpc_cidr" {
  description = "Address range of the VPC"
  value       = var.vpc_cidr
}

output "subnets" {
  description = "Subnets of the VPC"
  value = {
    public  = google_compute_subnetwork.public.ip_cidr_range
    private = google_compute_subnetwork.private.ip_cidr_range
    pods    = local.pods_cidr
    svc     = local.services_cidr
  }
}

output "cluster_name" {
  description = "GKE cluster name"
  value       = google_container_cluster.main.name
}

output "get_credentials_command" {
  description = "Run this to point kubectl at the cluster"
  value       = "gcloud container clusters get-credentials ${google_container_cluster.main.name} --zone ${var.zone} --project ${var.project_id}"
}

output "registry" {
  description = "Image registry path; append /<image>:<tag>"
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
}

output "backup_bucket" {
  description = "Bucket for database backups"
  value       = google_storage_bucket.backups.name
}

output "files_bucket" {
  description = "Bucket for attachments"
  value       = google_storage_bucket.files.name
}

output "secret_ids" {
  description = "Secret containers to fill in (values are not managed by Terraform)"
  value       = [for s in google_secret_manager_secret.secrets : s.secret_id]
}

output "workload_service_accounts" {
  description = "Google service account of each Kubernetes service account (annotate the KSA with it)"
  value       = { for k, sa in google_service_account.workload : local.ksa[k] => sa.email }
}

output "github_wif_provider" {
  description = "Set as the GitHub repository variable GCP_WIF_PROVIDER"
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "github_deploy_service_account" {
  description = "Set as the GitHub repository variable GCP_DEPLOY_SA"
  value       = google_service_account.ci.email
}
