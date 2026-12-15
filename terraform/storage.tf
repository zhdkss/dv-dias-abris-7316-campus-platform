resource "aws_ecr_repository" "app" {
  name                 = "${local.prefix}-campus-app"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # so that terraform destroy works

  image_scanning_configuration {
    scan_on_push = true
  }
}

data "aws_caller_identity" "current" {}

locals {
  # Bucket names are global, so the account number is appended.
  buckets = {
    backups = "${local.prefix}-backups-${data.aws_caller_identity.current.account_id}"
    files   = "${local.prefix}-files-${data.aws_caller_identity.current.account_id}"
  }

  # Secret containers. Terraform creates them empty; the values are added by
  # ops/sync-secrets.sh and never appear in the code or the state.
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

resource "aws_s3_bucket" "this" {
  for_each = local.buckets

  bucket        = each.value
  force_destroy = true # so that terraform destroy works with backups inside
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = aws_s3_bucket.this

  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = aws_s3_bucket.this

  bucket = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Backups older than backup_retention_days are deleted automatically.
resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.this["backups"].id

  rule {
    id     = "expire-backups"
    status = "Enabled"
    filter {}
    expiration {
      days = var.backup_retention_days
    }
  }
}

resource "aws_secretsmanager_secret" "this" {
  for_each = toset(local.secret_names)

  name                    = "${local.prefix}-${each.value}"
  recovery_window_in_days = 0 # destroy and apply again must work
}

# Where Fluent Bit sends the logs.
resource "aws_cloudwatch_log_group" "campus" {
  name              = "/${local.prefix}/campus"
  retention_in_days = 30
}
