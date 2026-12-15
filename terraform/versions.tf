terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Remote state in its own bucket, created once by bootstrap-state.sh and never
  # touched by terraform destroy. use_lockfile locks the state with an S3 object.
  backend "s3" {
    bucket       = "dv-dias-abris-7316-tfstate-813049909530"
    key          = "campus/terraform.tfstate"
    region       = "ap-southeast-2"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      project = var.resource_prefix
      managed = "terraform"
    }
  }
}
