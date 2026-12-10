locals {
  prefix = var.resource_prefix

  labels = {
    project = var.resource_prefix
    managed = "terraform"
  }

  # Subnets are carved out of vpc_cidr (10.110.0.0/16 for my variant):
  #   public  10.110.0.0/24    reserved for internet-facing VMs, none yet
  #   private 10.110.1.0/24    GKE nodes
  #   pods    10.110.64.0/18   secondary range
  #   services 10.110.128.0/20 secondary range
  public_cidr   = cidrsubnet(var.vpc_cidr, 8, 0)
  private_cidr  = cidrsubnet(var.vpc_cidr, 8, 1)
  pods_cidr     = cidrsubnet(var.vpc_cidr, 2, 1)
  services_cidr = cidrsubnet(var.vpc_cidr, 4, 8)

  # Kubernetes service accounts that receive a Google identity (Workload
  # Identity), as "namespace/name". The manifests must use the same names.
  ksa = {
    app        = "campus/app"
    backup     = "campus/backup"
    fluent_bit = "logging/fluent-bit"
  }

  # Secret containers. Terraform creates them empty; the values are added by
  # hand or by a script and never appear in the code or the state.
  secret_names = [
    "secret-key",
    "mysql-root-password",
    "mysql-admin-password",
    "mysql-app-rw-password",
    "mysql-app-ro-password",
    "clickhouse-admin-password",
    "clickhouse-analytics-password",
    "clickhouse-analyst-password",
    "grafana-admin-password",
  ]
}

resource "google_project_service" "apis" {
  for_each = toset([
    "compute.googleapis.com",
    "container.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "storage.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "sts.googleapis.com",
  ])

  service            = each.value
  disable_on_destroy = false
}
