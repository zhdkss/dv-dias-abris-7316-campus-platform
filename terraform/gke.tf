resource "google_container_cluster" "main" {
  name     = "${local.prefix}-gke"
  location = var.zone # zonal: no management fee for the first cluster

  network    = google_compute_network.main.id
  subnetwork = google_compute_subnetwork.private.id

  # The default pool is removed and replaced by the pool below.
  remove_default_node_pool = true
  initial_node_count       = 1
  deletion_protection      = false # the platform must be destroyable (destroy + apply proof)

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  master_authorized_networks_config {
    dynamic "cidr_blocks" {
      for_each = var.master_authorized_cidrs
      content {
        cidr_block   = cidr_blocks.value
        display_name = "allowed"
      }
    }
  }

  # kubectl can also use the cluster's DNS name, protected by IAM. CD uses it,
  # because GitHub-hosted runners have no fixed address to allow above.
  control_plane_endpoints_config {
    dns_endpoint_config {
      allow_external_traffic = true
    }
  }

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  release_channel {
    channel = "REGULAR"
  }

  # Pod logs are shipped by Fluent Bit (variant: cloud-logging-fluentbit), so
  # GKE's own workload log collection is switched off to avoid duplicates.
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = false # Prometheus runs in the cluster
    }
  }

  resource_labels = local.labels

  depends_on = [
    google_project_service.apis,
    google_compute_router_nat.main,
  ]
}

resource "google_container_node_pool" "main" {
  name     = "${local.prefix}-pool"
  cluster  = google_container_cluster.main.name
  location = var.zone

  initial_node_count = var.node_min_count
  autoscaling {
    min_node_count = var.node_min_count
    max_node_count = var.node_max_count
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type    = var.node_machine_type
    disk_size_gb    = 40
    disk_type       = "pd-balanced"
    service_account = google_service_account.nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]
    tags            = [local.prefix]
    labels          = local.labels

    metadata = {
      "disable-legacy-endpoints" = true
    }

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }

  depends_on = [google_project_iam_member.nodes]
}
