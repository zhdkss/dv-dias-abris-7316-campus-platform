# CSS4003 · Final Project Report — Board games library

| | |
|---|---|
| Student | DIAS ABRIS, S23067703, CSS4003-ENG-2 |
| Repository | https://github.com/zhdkss/dv-dias-abris-7316-campus-platform |
| Final commit / tag | tag `final` |
| Track | AWS, regular account, ap-southeast-2 (first built in AWS Academy Learner Lab) |
| Demo video | https://drive.google.com/drive/folders/14ln9zpp-KZCqTqt37zlUZ2b4rk1C92bh?usp=sharing |
| Live URL | http://dv-dias-abris-7316-alb-1799701558.ap-southeast-2.elb.amazonaws.com (kept until the end of 2026-12-19, see section 15) |

All evidence below is from the deployment in the regular AWS account (ap-southeast-2) unless it says otherwise.
The same drills in the first, Learner Lab deployment are kept in [evidence/learner-lab](evidence/learner-lab).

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
backups and attachments in S3, logs in CloudWatch. GitHub Actions assumes an IAM
role through OIDC and deploys through an SSM session; there is no SSH.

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
- VPC 10.110.0.0/16 and subnets: [terraform-output.txt](evidence/aws/terraform-output.txt)
- Firewall rules:

| Rule | Source | Port | Why |
|---|---|---|---|
| load balancer in | 0.0.0.0/0 | 80 | the public entry point |
| load balancer out | to nodes | 80 | forward requests |
| nodes in | load balancer group | 80 | ingress traffic |
| nodes in | nodes group | all | cluster traffic |
| nodes out | 0.0.0.0/0 | all | images and AWS APIs through NAT |

  Output: [network.txt](evidence/aws/network.txt)
- Database and SSH not public (3306, 8123, 9000, 6443 and 22 time out from the laptop): [db-not-public.txt](evidence/aws/db-not-public.txt); the nodes have no public addresses: [network.txt](evidence/aws/network.txt)
- No keys on VMs or pods; nodes use the role `dv-dias-abris-7316-node` from Terraform: [identity.txt](evidence/aws/identity.txt)

## 5. Docker and registry
- [Dockerfile](../Dockerfile); user uid 10001: [identity.txt](evidence/aws/identity.txt); compressed size about 116 MB, immutable tags, scan on push: [registry.txt](evidence/aws/registry.txt)
- Semver tags `0.4.0` and `0.4.1` next to the commit tags: [registry.txt](evidence/aws/registry.txt)

## 6. Orchestration
- Nodes and resources: [cluster.txt](evidence/aws/cluster.txt); manifests: [k8s](../k8s)
- Probes and limits: [deployment.yaml](../k8s/base/deployment.yaml)
- HPA 2 to 6 at 50% CPU: [before](evidence/aws/hpa-before.txt), [after](evidence/aws/hpa-after.txt)
- Node drain, 18426 requests through the public load balancer, all 200: [node-drain.txt](evidence/aws/node-drain.txt)
- Rolling update, 16897 requests all 200: [rolling-update.txt](evidence/aws/rolling-update.txt)
- Rollback, 12139 requests all 200: [rollback.txt](evidence/aws/rollback.txt)
- The load came from the server host to the public URL. Load from my laptop to Sydney lost a few requests to network timeouts (about 0.5 s per round trip), which says nothing about the platform

## 7. Database
- MySQL 8.4 self-hosted in the cluster; roles and policy: [roles.sh](../k8s/base/mysql/roles.sh)
- Grants and rejected weak passwords: [mysql-check.txt](evidence/aws/mysql-check.txt)
- Password API: job `password-policy` in CI
- Backups in S3, one every night at 01:14 UTC since 2026-12-16: [backup.txt](evidence/aws/backup.txt); 14-day lifecycle: [lifecycle.txt](evidence/aws/lifecycle.txt)
- Restore test from S3: table dropped, API 500, restored in 1 s, 5 games back, API 200: [restore.txt](evidence/aws/restore.txt)
- ClickHouse: [clickhouse-check.txt](evidence/aws/clickhouse-check.txt). After three days every query failed with `MEMORY_LIMIT_EXCEEDED`: ClickHouse's own system log tables had grown inside the 1 GiB container. They are turned off ([low-memory.xml](../k8s/base/clickhouse/low-memory.xml), release 0.4.1)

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
- main deploy run: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/50295496024
- tag `v0.4.1` run, deploy to `prod` after manual approval: https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/50298247535
- In the Learner Lab: main deploy https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/48651074790 and `v0.3.0` to prod https://github.com/zhdkss/dv-dias-abris-7316-campus-platform/actions/runs/48651420316
- Failed runs that were fixed: a broken line break in the build command (PR 28); the shared OIDC provider removed with another project (PR 34); GitHub's immutable OIDC subject (PR 35)
- Rollback: `kubectl -n campus rollout undo deployment/app` ([rollback.txt](evidence/aws/rollback.txt)) or the `cd` workflow with an older tag
- Cloud auth from CI: GitHub OIDC and the role `dv-dias-abris-7316-github-deploy`; no AWS keys in GitHub ([ADR 0004](adr/0004-deploy-through-ssm-and-oidc.md))

## 13. Infrastructure as code
- [terraform](../terraform); state in the S3 bucket from [bootstrap-state.sh](../terraform/bootstrap-state.sh) with a lock file, never in git
- Clean plan after apply, 60 resources: [terraform-plan-clean.txt](evidence/aws/terraform-plan-clean.txt)
- Destroy and apply from zero, then deploy and health check (in the Learner Lab): [rebuild-from-zero.txt](evidence/learner-lab/rebuild-from-zero.txt)

## 14. Decisions

| # | Decision | Alternatives | Why |
|---|---|---|---|
| [0001](adr/0001-aws-k3s.md) | k3s on two EC2 nodes | EKS, GKE, rented server | EKS control plane costs half the credits |
| [0002](adr/0002-self-hosted-databases.md) | databases in the cluster | managed, separate VM | required self-hosted, fewer VMs |
| [0003](adr/0003-secret-sync.md) | sync script | External Secrets, CSI driver | fewer parts |
| [0004](adr/0004-deploy-through-ssm-and-oidc.md) | OIDC role, deploy through an SSM session | access keys, self-hosted runner, SSH | no stored keys, no open ports |

## 15. Cost and teardown
Monthly estimate for ap-southeast-2 from list prices (not a saved Pricing Calculator estimate):

| Item | USD per month |
|---|---|
| m7i-flex.large (server) | about 88 |
| c7i-flex.large (agent) | about 78 |
| NAT gateway | about 43 |
| Application load balancer | about 20 |
| Disks, S3, ECR, secrets, logs | about 15 |
| Total | about 244 (8 per day) |

- The account's 140 USD of credits pay for it; a spend limit of 80 USD pauses the project instead of charging the card
- The account was shared with another course project. Its 16 on-demand vCPU were full, so the agent node is optional in Terraform (`enable_agent`) and was added after that project was removed
- Teardown after the defence: `terraform destroy`. The Learner Lab platform was destroyed the same way: [terraform-destroy.txt](evidence/learner-lab/terraform-destroy.txt), 41 resources, nothing left

## 16. Reflection
I built a platform on AWS. It runs on two servers and hosts the application and
its data. It has MySQL and ClickHouse, log collection and monitoring. Backups go
to S3. Updates are delivered through GitHub after a manual approval.

Several things went wrong on the way. At first the application returned an error
on every request, because the exact version of one of its dependencies was not
pinned. I pinned it and the application worked.

I first planned to use GCP, but it required a prepayment, so I moved to AWS
Learner Lab. In this environment I could not create the storage buckets in the
usual way, so I created them with CloudFormation. Later I moved the whole
platform to a regular AWS account. There Terraform could create everything,
including IAM roles, so GitHub now logs in to AWS through OIDC without stored
keys, and the Terraform state is in S3.

After the first deployment the site returned 404, because the routing rule for
its address was created in the wrong namespace. I moved it and the site opened.
I also found that the metrics page stopped working when the database failed, so
the monitoring could not show the other errors. I fixed it so that a database
failure does not hide the rest of the system.

One more mistake was found by the first real delivery run: a typo in `cd.yml`.
I fixed it and the delivery went through.

The regular account was shared with my other course project, and that caused
new problems. Its vCPU quota was full, so the second node had to wait. When I
removed the other project, it also removed the GitHub login provider that both
projects used, so my deliveries failed until Terraform created its own. AWS also
started to refuse Run Command, so the scripts now run through Session Manager.
GitHub had changed the format of its login tokens, so I fixed the role's trust
rule. Finally, ClickHouse ran out of memory after three days because of its own
internal logs, and I turned them off.

If I started again, I would set up automatic checks of every change earlier,
connect the cloud at the start of the project, keep the infrastructure state
in remote storage and not share a cloud account between projects. Then problems would be easier to find and fix.

The project has limits. If the server node that runs the databases fails,
both databases can stop at once. So this is a
learning project, not a system built to run without interruptions.
