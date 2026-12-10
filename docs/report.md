# CSS4003 · Final Project Report — Board games library

| | |
|---|---|
| Student | DIAS ABRIS, S23067703, CSS4003-ENG-2 |
| Repository | https://github.com/zhdkss/dv-dias-abris-7316-campus-platform |
| Final commit / tag | TODO (`final`) |
| Track | GCP |
| Demo video | TODO |
| Live URL | TODO |

Lines marked **TODO (cloud)** need the real GCP deployment. Evidence marked
"local" comes from a k3s cluster on a laptop and is not proof of the cloud setup.

## 0. My variant

| Field | My value | Where it is applied |
|---|---|---|
| theme | Board games library | [README](../README.md), `players` field |
| resource_prefix | dv-dias-abris-7316 | [variables.tf](../terraform/variables.tf) |
| vpc_cidr | 10.110.0.0/16 | [variables.tf](../terraform/variables.tf) |
| db_engine | mysql | [mysql-statefulset.yaml](../k8s/base/mysql-statefulset.yaml) |
| clickhouse_required | yes | [clickhouse-statefulset.yaml](../k8s/base/clickhouse-statefulset.yaml) |
| cluster | managed-k8s-if-credits | [gke.tf](../terraform/gke.tf) |
| logging_stack | cloud-logging-fluentbit | [k8s/logging](../k8s/logging) |
| password_min_length | 16 | [roles.sh](../k8s/base/mysql/roles.sh), [CI check](../ci/check_password_policy.sh) |
| password_require_symbol | no | same files |
| hpa_cpu_target | 50 | [hpa.yaml](../k8s/base/hpa.yaml) |
| alert_error_rate_pct | 5 | [alerts.yml](../k8s/monitoring/files/alerts.yml) |
| alert_p95_ms | 400 | [alerts.yml](../k8s/monitoring/files/alerts.yml) |
| backup_cron_utc | 14 1 * * * | [backup-cronjob.yaml](../k8s/base/backup-cronjob.yaml) |
| backup_retention_days | 14 | [storage.tf](../terraform/storage.tf) |

## 1. Architecture
Diagram: [README](../README.md#architecture). Users reach the app through the
Google load balancer. The app, MySQL, ClickHouse and monitoring run in a private
GKE cluster. Images are in Artifact Registry, secrets in Secret Manager, backups
and attachments in Cloud Storage, logs in Cloud Logging. GitHub Actions deploys
with a short-lived identity.

## 2. Linux operations
- Scripts: [backup.sh](../ops/backup.sh), [restore.sh](../ops/restore.sh), [healthcheck.sh](../ops/healthcheck.sh)
- Schedule: [CronJob](../k8s/base/backup-cronjob.yaml). Recent runs: TODO (cloud)
- VM bootstrap: there are no hand-built VMs; GKE nodes are configured by the node pool in [gke.tf](../terraform/gke.tf)
- Evidence: TODO (cloud)

## 3. Git workflow
- Branch protection on `main` with required checks: TODO (screenshot)
- Pull requests: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/pulls?q=is%3Apr+is%3Amerged
- Releases: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/releases, [CHANGELOG](../CHANGELOG.md)
- gitleaks on full history: job `secret-scan` (fetch-depth 0) in https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions

## 4. Cloud and network
- VPC and subnets: TODO (cloud) `terraform output`
- Firewall: [network.tf](../terraform/network.tf) allows internal traffic and Google load balancer ranges. Table: TODO (cloud)
- Database not public: TODO (cloud), try to connect from the laptop
- No keys on VMs: TODO (cloud)

## 5. Docker and registry
- [Dockerfile](../Dockerfile); size and user: [image.txt](evidence/image.txt) (463 MB, uid 10001)
- Registry listing: TODO (cloud)

## 6. Orchestration
- Manifests: [k8s](../k8s); nodes and resources: TODO (cloud)
- Local results (rolling restart without failed requests, rollback, HPA 2 to 6): [k8s/README](../k8s/README.md). Repeat in the cloud: TODO
- Node failure drill: TODO (cloud)

## 7. Database
- MySQL 8.4 in the cluster. Roles and policy: [roles.sh](../k8s/base/mysql/roles.sh)
- Proof of grants and rejected weak passwords (local): [mysql-check-local.txt](evidence/mysql-check-local.txt)
- Password API: job `password-policy` in CI
- Backups in object storage and 14-day retention: TODO (cloud)
- Restore test (local): three games added, table dropped, API 500, restored, three rows back ([k8s/README](../k8s/README.md)). Repeat from the bucket: TODO
- ClickHouse (local): [clickhouse-check-local.txt](evidence/clickhouse-check-local.txt)

## 8. Secrets
- [docs/secrets.md](secrets.md): Secret Manager, copied to Kubernetes Secrets, mounted as files
- Rotation tested locally with a stand-in for gcloud. Real run: TODO (cloud)
- Nothing in git or images: `secret-scan` and `image-scan` jobs; image history: TODO

## 9. Security checks

| Gate | Tool | Workflow | Blocking |
|---|---|---|---|
| Secrets | gitleaks | [ci.yml](../.github/workflows/ci.yml) | yes |
| Image | Trivy | ci.yml | yes |
| Dependencies | pip-audit | ci.yml | yes |
| IaC | trivy config | ci.yml | yes |
| Password policy | check_password_policy.sh | ci.yml | yes |

- Blocked and fixed: pip-audit failed on opentelemetry-api 1.45.0; fixed in commit ee56d27 (https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/47624998741 then https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/47625045475)
- Exceptions with reasons: [.trivyignore.yaml](../.trivyignore.yaml), [trivy-secret.yaml](../trivy-secret.yaml)

## 10. Monitoring
- [docs/monitoring.md](monitoring.md), [dashboard](../k8s/monitoring/files/red-dashboard.json)
- Alert fired on purpose (local): [alert-fired-local.json](evidence/alert-fired-local.json)
- Screenshots of targets, dashboard, alert: TODO (cloud)

## 11. Logging
- Fluent Bit to Cloud Logging, 30 days: [docs/logging.md](logging.md)
- Trace (local): [log-trace-local.json](evidence/log-trace-local.json). Cloud query: TODO

## 12. CI/CD
- [ci.yml](../.github/workflows/ci.yml), [cd.yml](../.github/workflows/cd.yml)
- main deploy run, tag release with approval, rollback proof: TODO (cloud)
- Cloud auth: Workload Identity Federation ([github.tf](../terraform/github.tf))

## 13. Infrastructure as code
- [terraform](../terraform); state is local and ignored by git
- Clean plan, destroy and apply from zero: TODO (cloud)

## 14. Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| [0001](adr/0001-gcp-managed-kubernetes.md) | zonal GKE | EKS in Learner Lab, k3s on VMs | trial credit, managed nodes |
| [0002](adr/0002-self-hosted-databases.md) | databases in the cluster | Cloud SQL, separate VM | own roles and backups, cost |
| [0003](adr/0003-secret-sync.md) | sync script | External Secrets, CSI driver | fewer parts |
| [0004](adr/0004-ci-identity-and-api-access.md) | OIDC and DNS endpoint | key in GitHub, open API, own runner | no long-lived keys |

## 15. Cost and teardown
- Estimate: [README](../README.md#cost-estimate); Pricing Calculator link: TODO
- terraform destroy output: TODO (cloud)

## 16. Reflection
TODO: write in your own words. Facts from the project to draw on: the template
returned 500 on every request because of an unpinned dependency; pods stayed
Ready while every query failed; no database replication and no alert
notifications yet.
