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

# The lab's policy denies s3:GetBucketObjectLockConfiguration, which the
# aws_s3_bucket resource always reads, so the buckets are made by CloudFormation.
resource "aws_cloudformation_stack" "buckets" {
  name = "${local.prefix}-buckets"

  template_body = jsonencode({
    Resources = {
      for key, name in local.buckets : "${title(key)}Bucket" => {
        Type = "AWS::S3::Bucket"
        Properties = merge(
          {
            BucketName = name
            PublicAccessBlockConfiguration = {
              BlockPublicAcls       = true
              BlockPublicPolicy     = true
              IgnorePublicAcls      = true
              RestrictPublicBuckets = true
            }
            BucketEncryption = {
              ServerSideEncryptionConfiguration = [
                { ServerSideEncryptionByDefault = { SSEAlgorithm = "AES256" } }
              ]
            }
          },
          # Backups older than backup_retention_days are deleted automatically.
          key == "backups" ? {
            LifecycleConfiguration = {
              Rules = [{ Id = "expire-backups", Status = "Enabled", ExpirationInDays = var.backup_retention_days }]
            }
          } : {}
        )
      }
    }
  })
}

# CloudFormation cannot delete a bucket with objects, so empty them first.
resource "terraform_data" "empty_buckets" {
  for_each = local.buckets

  input = each.value

  provisioner "local-exec" {
    when    = destroy
    command = "aws s3 rm s3://${self.input} --recursive"
  }

  depends_on = [aws_cloudformation_stack.buckets]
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
