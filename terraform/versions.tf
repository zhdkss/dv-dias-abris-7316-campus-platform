terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  # State stays local and is ignored by git (*.tfstate in .gitignore).
  # To use a bucket instead, create it by hand and add a "gcs" backend block.
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}
