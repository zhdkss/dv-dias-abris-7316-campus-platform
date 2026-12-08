variable "project_id" {
  description = "GCP project ID (not the display name). Set it in terraform.tfvars, which is not committed."
  type        = string
}

variable "resource_prefix" {
  description = "Start of every resource name (variant: resource_prefix)."
  type        = string
  default     = "dv-dias-abris-7316"
}

variable "vpc_cidr" {
  description = "Address range of the VPC; subnets are carved out of it (variant: vpc_cidr)."
  type        = string
  default     = "10.110.0.0/16"
}

variable "region" {
  description = "Region for everything. Frankfurt is close to Almaty."
  type        = string
  default     = "europe-west3"
}

variable "zone" {
  description = "Zone of the GKE cluster. A zonal cluster has no management fee for the first one."
  type        = string
  default     = "europe-west3-a"
}

variable "node_machine_type" {
  description = "Machine type of the GKE nodes. App, MySQL, ClickHouse, Prometheus and Grafana need about 8 GB per node."
  type        = string
  default     = "e2-standard-2"
}

variable "node_min_count" {
  description = "Minimum nodes in the pool. The assignment needs at least 2 for the node failure drill."
  type        = number
  default     = 2

  validation {
    condition     = var.node_min_count >= 2
    error_message = "A managed cluster needs at least 2 nodes."
  }
}

variable "node_max_count" {
  description = "Maximum nodes the cluster autoscaler may add."
  type        = number
  default     = 3
}

variable "master_authorized_cidrs" {
  description = "Who may reach the Kubernetes API. Put your own IP as x.x.x.x/32. GitHub-hosted runners have no fixed address, so CD needs a wider range."
  type        = list(string)
  default     = []
}

variable "backup_retention_days" {
  description = "Backups older than this are deleted by the bucket lifecycle rule (variant: backup_retention_days)."
  type        = number
  default     = 14

  validation {
    condition     = var.backup_retention_days >= 1
    error_message = "Retention must be at least one day."
  }
}

variable "github_repository" {
  description = "Repository (owner/name) whose GitHub Actions may deploy."
  type        = string
  default     = "zhdkss/dv-dias-abris-7316-campus-platform"
}
