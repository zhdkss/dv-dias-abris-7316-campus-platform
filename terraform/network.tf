resource "google_compute_network" "main" {
  name                    = "${local.prefix}-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.apis]
}

resource "google_compute_subnetwork" "public" {
  name          = "${local.prefix}-public"
  region        = var.region
  network       = google_compute_network.main.id
  ip_cidr_range = local.public_cidr

  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.1
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# Nodes live here. They have no public IP; outbound traffic goes through Cloud NAT.
resource "google_compute_subnetwork" "private" {
  name                     = "${local.prefix}-private"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = local.private_cidr
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = local.pods_cidr
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = local.services_cidr
  }

  log_config {
    aggregation_interval = "INTERVAL_10_MIN"
    flow_sampling        = 0.1
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

resource "google_compute_router" "main" {
  name    = "${local.prefix}-router"
  region  = var.region
  network = google_compute_network.main.id
}

resource "google_compute_router_nat" "main" {
  name                               = "${local.prefix}-nat"
  router                             = google_compute_router.main.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "LIST_OF_SUBNETWORKS"

  subnetwork {
    name                    = google_compute_subnetwork.private.id
    source_ip_ranges_to_nat = ["ALL_IP_RANGES"]
  }

  log_config {
    enable = true
    filter = "ERRORS_ONLY"
  }
}

# Firewall. Everything not allowed below is denied by GCP's implied rule.
# There is no SSH rule at all: nodes are managed through the Kubernetes API.
# There is no rule that opens a port to 0.0.0.0/0: public traffic enters only
# through Google's HTTP(S) load balancer, whose health checks and proxies come
# from the two ranges below.

resource "google_compute_firewall" "internal" {
  name      = "${local.prefix}-allow-internal"
  network   = google_compute_network.main.name
  direction = "INGRESS"
  priority  = 1000

  source_ranges = [var.vpc_cidr]

  allow {
    protocol = "tcp"
  }
  allow {
    protocol = "udp"
  }
  allow {
    protocol = "icmp"
  }
}

resource "google_compute_firewall" "load_balancer" {
  name      = "${local.prefix}-allow-load-balancer"
  network   = google_compute_network.main.name
  direction = "INGRESS"
  priority  = 1000

  # Google front ends and health checkers. This is how 80/443 reach the app.
  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = [local.prefix]

  allow {
    protocol = "tcp"
    ports    = ["80", "443", "8000", "10256", "30000-32767"]
  }
}
