#!/usr/bin/env bash
# One-time step before the first terraform init: the bucket that holds the
# Terraform state. It lives outside Terraform, so terraform destroy never
# removes the state of the platform it is destroying.
set -euo pipefail

region=ap-southeast-2
account=$(aws sts get-caller-identity --query Account --output text)
bucket="dv-dias-abris-7316-tfstate-$account"

if aws s3api head-bucket --bucket "$bucket" 2>/dev/null; then
  echo "state bucket $bucket already exists"
  exit 0
fi
aws s3api create-bucket --bucket "$bucket" --region "$region" \
  --create-bucket-configuration "LocationConstraint=$region" >/dev/null
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$bucket" --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-bucket-tagging --bucket "$bucket" \
  --tagging 'TagSet=[{Key=project,Value=dv-dias-abris-7316},{Key=managed,Value=bootstrap-state.sh}]'
echo "created $bucket"
