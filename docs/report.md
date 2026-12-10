# CSS4003 · Final Project Report — Board games library

| | |
|---|---|
| Student | DIAS ABRIS, S23067703, CSS4003-ENG-2 |
| Repository | https://github.com/zhdkss/dv-dias-abris-7316-campus-platform |
| Final commit / tag | tag `final` |
| Track | AWS (Academy Learner Lab) |
| Demo video | https://drive.google.com/drive/folders/14ln9zpp-KZCqTqt37zlUZ2b4rk1C92bh?usp=sharing |
| Live URL | http://dv-dias-abris-7316-alb-1297560637.us-east-1.elb.amazonaws.com (destroyed after testing, see section 15) |

All evidence below is from the AWS deployment unless it says otherwise.

## 0. My variant

| Field | My value | Where it is applied |
|---|---|---|
| theme | Board games library | [README](../README.md), `players` field |
| resource_prefix | dv-dias-abris-7316 | [variables.tf](../terraform/variables.tf) |
| vpc_cidr | 10.110.0.0/16 | [variables.tf](../terraform/variables.tf) |
| db_engine | mysql | [mysql-statefulset.yaml](../k8s/base/mysql-statefulset.yaml) |
| clickhouse_required | yes | [clickhouse-statefulset.yaml](../k8s/base/clickhouse-statefulset.yaml) |
| cluster | managed-k8s-if-credits | [cluster.tf](../terraform/cluster.tf): fallback k3s on 2 nodes |
| logging_stack | cloud-logging-fluentbit | [k8s/logging](../k8s/logging) |
| password_min_length | 16 | [roles.sh](../k8s/base/mysql/roles.sh), [CI check](../ci/check_password_policy.sh) |
| password_require_symbol | no | same files |
| hpa_cpu_target | 50 | [hpa.yaml](../k8s/base/hpa.yaml) |
| alert_error_rate_pct | 5 | [alerts.yml](../k8s/monitoring/files/alerts.yml) |
| alert_p95_ms | 400 | [alerts.yml](../k8s/monitoring/files/alerts.yml) |
| backup_cron_utc | 14 1 * * * | [backup-cronjob.yaml](../k8s/base/backup-cronjob.yaml) |
| backup_retention_days | 14 | [storage.tf](../terraform/storage.tf) |

## 1. Architecture
Diagram: [README](../README.md#architecture). Users reach the app through a
public load balancer. Two k3s nodes in a private subnet run the app, MySQL,
ClickHouse and monitoring. Images are in ECR, secrets in Secrets Manager,
backups and attachments in S3, logs in CloudWatch. GitHub Actions deploys through
SSM.

## 2. Linux operations
- Scripts: [backup.sh](../ops/backup.sh), [restore.sh](../ops/restore.sh), [healthcheck.sh](../ops/healthcheck.sh)
- Schedule: [CronJob](../k8s/base/backup-cronjob.yaml), `14 1 * * *` UTC; a run: [backup.txt](evidence/aws/backup.txt)
- VM bootstrap: [server.sh](../terraform/user_data/server.sh), [agent.sh](../terraform/user_data/agent.sh) (user data)
- Evidence: [healthcheck.txt](evidence/aws/healthcheck.txt)

## 3. Git workflow
- Branch protection on `main`: pull request required, six required checks (`test`, `secret-scan`, `dependency-audit`, `image-scan`, `iac-scan`, `password-policy`), branch must be up to date, no bypass for administrators, no force pushes, no deletion. Screenshot in the PDF report
- Pull requests: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/pulls?q=is%3Apr+is%3Amerged
- Releases: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/releases, [CHANGELOG](../CHANGELOG.md)
- gitleaks on full history: job `secret-scan` in https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions

## 4. Cloud and network
- VPC 10.110.0.0/16 and subnets: [terraform-output.txt](evidence/terraform-output.txt)
- Firewall rules:

| Rule | Source | Port | Why |
|---|---|---|---|
| load balancer in | 0.0.0.0/0 | 80 | the public entry point |
| load balancer out | to nodes | 80 | forward requests |
| nodes in | load balancer group | 80 | ingress traffic |
| nodes in | nodes group | all | cluster traffic |
| nodes out | 0.0.0.0/0 | all | images and AWS APIs through NAT |

  Output: [network.txt](evidence/aws/network.txt)
- Database not public (attempt from the laptop): [db-not-public.txt](evidence/aws/db-not-public.txt)
- No keys on VMs or pods; nodes use `LabRole`: [identity.txt](evidence/aws/identity.txt)

## 5. Docker and registry
- [Dockerfile](../Dockerfile); user uid 10001: [identity.txt](evidence/aws/identity.txt); compressed size about 110 MB: [registry.txt](evidence/aws/registry.txt)
- Semver tag `0.3.0` next to the commit tags: [registry-tags.txt](evidence/aws/registry-tags.txt)

## 6. Orchestration
- Nodes and resources: [cluster.txt](evidence/aws/cluster.txt); manifests: [k8s](../k8s)
- Probes and limits: [deployment.yaml](../k8s/base/deployment.yaml)
- HPA 2 to 6 at 50% CPU: [before](evidence/aws/hpa-before.txt), [after](evidence/aws/hpa-after.txt)
- Node drain, 1661 requests all 200: [node-drain.txt](evidence/aws/node-drain.txt)
- Rolling update, 1788 requests all 200: [rolling-update.txt](evidence/aws/rolling-update.txt)
- Rollback, 891 requests all 200: [rollback.txt](evidence/aws/rollback.txt)

## 7. Database
- MySQL 8.4 self-hosted in the cluster; roles and policy: [roles.sh](../k8s/base/mysql/roles.sh)
- Grants and rejected weak passwords: [mysql-check.txt](evidence/aws/mysql-check.txt)
- Password API: job `password-policy` in CI
- Backups in S3: [backup.txt](evidence/aws/backup.txt); 14-day lifecycle: [lifecycle.txt](evidence/aws/lifecycle.txt)
- Restore test from S3: [restore.txt](evidence/aws/restore.txt)
- ClickHouse: [clickhouse-check.txt](evidence/aws/clickhouse-check.txt)

## 8. Secrets
- AWS Secrets Manager, copied to Kubernetes Secrets, mounted as files: [docs/secrets.md](secrets.md)
- Rotation: [secrets.txt](evidence/aws/secrets.txt)
- Nothing in git or images: `secret-scan` and `image-scan` jobs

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
- Targets up and alert fired on purpose: [alert.txt](evidence/aws/alert.txt)
- Targets, rules and Grafana status from the cluster: [monitoring.txt](evidence/aws/monitoring.txt)
- [Dashboard JSON](../k8s/monitoring/files/red-dashboard.json); screenshot in the PDF report
- Rules: [alerts.yml](../k8s/monitoring/files/alerts.yml) (5xx > 5%, p95 > 400 ms, database down, app down)
- Drill description: [monitoring.md](monitoring.md)

## 11. Logging
- Fluent Bit to CloudWatch Logs, 30 days: [logging.md](logging.md)
- One request traced by `request_id`: [logs.txt](evidence/aws/logs.txt)

## 12. CI/CD
- [ci.yml](../.github/workflows/ci.yml), [cd.yml](../.github/workflows/cd.yml)
- main deploy run: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/48651074790
- tag `v0.3.0` run, deploy to `prod` after manual approval: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/48651420316
- The first main deploy failed on a broken line break in the build command and was fixed in PR 28
- Rollback: `kubectl -n campus rollout undo deployment/app` ([rollback.txt](evidence/aws/rollback.txt)) or the `cd` workflow with an older tag
- Cloud auth from CI: short-lived Learner Lab credentials, a known limitation ([ADR 0004](adr/0004-deploy-through-ssm.md))

## 13. Infrastructure as code
- [terraform](../terraform); state is local and ignored by git
- Clean plan after apply: [terraform-plan-clean.txt](evidence/terraform-plan-clean.txt)
- Destroy and apply from zero, then deploy and health check: [rebuild-from-zero.txt](evidence/aws/rebuild-from-zero.txt)

## 14. Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| [0001](adr/0001-aws-learner-lab-k3s.md) | k3s on EC2 in Learner Lab | GKE, EKS, rented server | budget, allowed track |
| [0002](adr/0002-self-hosted-databases.md) | databases in the cluster | managed, separate VM | required self-hosted, fewer VMs |
| [0003](adr/0003-secret-sync.md) | sync script | External Secrets, CSI driver | fewer parts |
| [0004](adr/0004-deploy-through-ssm.md) | deploy through SSM | self-hosted runner, SSH | no open ports |

## 15. Cost and teardown
Monthly estimate for us-east-1 from list prices (not a saved Pricing Calculator estimate):

| Item | USD per month |
|---|---|
| 2 x t3.large | about 120 |
| NAT gateway | about 33 |
| Application load balancer | about 18 |
| Disks, S3, ECR, secrets, logs | about 15 |
| Total | about 185 (6 per day) |

- Teardown: [terraform-destroy.txt](evidence/terraform-destroy.txt), 41 resources destroyed; no instances, load balancers, NAT gateways, addresses, buckets or repositories were left

## 16. Reflection
I built a platform on AWS. It runs on two servers and hosts the application and
its data. It has MySQL and ClickHouse, log collection and monitoring. Backups go
to S3. Updates are delivered through GitHub after a manual approval.

Several things went wrong on the way. At first the application returned an error
on every request, because the exact version of one of its dependencies was not
pinned. I pinned it and the application worked.

I first planned to use GCP, but it required a prepayment, so I moved to AWS
Learner Lab. In this environment I could not create the storage buckets in the
usual way, so I created them with CloudFormation.

After the first deployment the site returned 404, because the routing rule for
its address was created in the wrong namespace. I moved it and the site opened.
I also found that the metrics page stopped working when the database failed, so
the monitoring could not show the other errors. I fixed it so that a database
failure does not hide the rest of the system.

One more mistake was found by the first real delivery run: a typo in `cd.yml`.
I fixed it and the delivery went through.

If I started again, I would set up automatic checks of every change earlier,
connect the cloud at the start of the project and keep the infrastructure state
in remote storage. Then problems would be easier to find and fix.

The project has limits. The Learner Lab credentials are temporary. If the cluster
that runs the databases fails, both databases can stop at once. So this is a
learning project, not a system built to run without interruptions.
