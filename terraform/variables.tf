variable "region" {
  description = "AWS Academy Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"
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

variable "instance_type" {
  description = "Both k3s nodes. Each must be able to hold the app pods alone during the node drill."
  type        = string
  default     = "t3.large"
}

variable "instance_profile" {
  description = "Learner Lab does not allow creating IAM roles; this profile already exists."
  type        = string
  default     = "LabInstanceProfile"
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
