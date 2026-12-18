variable "region" {
  description = "The account project is assigned to Sydney; other regions need the paid plan."
  type        = string
  default     = "ap-southeast-2"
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

# Both types are in the free plan list and fit the Sydney zones. The server also
# runs the databases and monitoring, so it gets the bigger one.
variable "server_instance_type" {
  description = "k3s server node: databases, monitoring and app pods (8 GiB)."
  type        = string
  default     = "m7i-flex.large"
}

variable "agent_instance_type" {
  description = "k3s agent node: it must hold the app pods alone during the node drill (4 GiB)."
  type        = string
  default     = "c7i-flex.large"
}

variable "enable_agent" {
  description = "Create the second node. The account's vCPU quota is shared with another project; false keeps a one-node cluster until the quota is raised."
  type        = bool
  default     = true
}

variable "agent_spot" {
  description = "Run the agent as a spot instance (has its own quota, but needs the account's advanced features)."
  type        = bool
  default     = false
}

variable "github_repository" {
  description = "Repository allowed to assume the delivery role through OIDC."
  type        = string
  default     = "zhdkss/dv-dias-abris-7316-campus-platform"
}

variable "github_subject_prefix" {
  description = "Start of the OIDC sub claim. The repository uses GitHub's immutable subject (owner and repository ids), see: gh api repos/<repo>/actions/oidc/customization/sub"
  type        = string
  default     = "repo:zhdkss@148850279/dv-dias-abris-7316-campus-platform@1483912157"
}

variable "budget_email" {
  description = "Address for the budget alerts. Empty means no budget. Pass it with TF_VAR_budget_email, never commit it."
  type        = string
  default     = ""
}

variable "budget_limit_usd" {
  description = "Monthly limit of the budget alert."
  type        = number
  default     = 40
}

variable "k3s_version" {
  type    = string
  default = "v1.31.4+k3s1"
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
