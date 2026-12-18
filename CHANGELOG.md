# Changelog

## 0.4.1 - 2026-12-18

### Fixed
- ClickHouse system log tables grew for days and pushed queries over the 1 GiB memory limit; they are turned off

## 0.4.0 - 2026-12-18

### Changed
- The platform moved from AWS Academy Learner Lab to a regular AWS account in ap-southeast-2
- Terraform state is kept in S3 with a lock file
- GitHub Actions reaches AWS through an OIDC role; no AWS keys are stored in GitHub
- Commands on the server run through Session Manager instead of Run Command

### Added
- Own IAM roles for the nodes and for delivery
- Optional agent node (`enable_agent`) for a full vCPU quota

### Fixed
- OIDC trust policy matches GitHub's immutable subject claim

## 0.3.0 - 2026-12-10

### Added
- ClickHouse for analytics events
- MySQL backups, restore and health check scripts, scheduled backup job
- Prometheus, Grafana RED dashboard and alerts
- Fluent Bit logging, secret sync and password rotation
- Delivery workflow

### Changed
- The platform runs on AWS (k3s on two EC2 nodes) instead of the planned GCP

### Fixed
- Ingress was created outside the `campus` namespace
- `/metrics` failed together with a broken table and hid the errors

## 0.2.0 - 2026-12-06

### Added
- Terraform for the GCP platform
- Kubernetes manifests with HPA and disruption budget
- Self-hosted MySQL with roles and password policy

## 0.1.0 - 2026-12-06

### Added
- Application from the course template, themed as a board games library
- CI with tests, secret, dependency, image and configuration scans

The tags 0.1.0 and 0.2.0 were added on 2026-12-09 to the commits that
completed those stages.
