# Terraform: GCP platform

Creates the network, the GKE cluster, the registry, the buckets, the service accounts and the secret containers. Every name starts with `dv-dias-abris-7316` (variant `resource_prefix`).

## What it builds

| File | Resources |
|---|---|
| `network.tf` | VPC, public and private subnets with secondary ranges, Cloud NAT, firewall rules |
| `gke.tf` | Zonal private GKE cluster, node pool of 2 to 3 nodes |
| `iam.tf` | Service accounts for nodes and workloads, Workload Identity bindings, least-privilege roles |
| `storage.tf` | Artifact Registry, backup bucket (lifecycle: 14 days), files bucket, empty Secret Manager secrets |
| `outputs.tf` | Cluster, registry, buckets, secret IDs, service accounts |

Address plan from the variant CIDR `10.110.0.0/16`:

| Range | Use |
|---|---|
| `10.110.0.0/24` | public subnet (no VMs yet) |
| `10.110.1.0/24` | private subnet, GKE nodes |
| `10.110.64.0/18` | pods |
| `10.110.128.0/20` | services |

## Network and identity rules

- Nodes have no public IP. Outbound traffic goes through Cloud NAT.
- No firewall rule opens a port to `0.0.0.0/0` and there is no SSH rule. Public traffic enters only through Google's HTTP(S) load balancer.
- The database runs inside the cluster on private nodes, so it cannot be reached from the internet.
- No service account keys exist. Nodes use their service account; pods use Workload Identity.
- Secret values are not in Terraform. Fill the secrets by hand or with a script, for example:
  `printf '%s' "$VALUE" | gcloud secrets versions add dv-dias-abris-7316-secret-key --data-file=-`

## Use it

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # set project_id and your IP
terraform init
terraform plan
terraform apply
terraform plan      # must say: No changes
terraform destroy   # when finished; apply brings everything back
```

Log in first with `gcloud auth application-default login`. State is a local file that git ignores.

## Variables

| Variable | Default | Meaning |
|---|---|---|
| `project_id` | none | GCP project ID |
| `resource_prefix` | `dv-dias-abris-7316` | start of every name |
| `vpc_cidr` | `10.110.0.0/16` | VPC range |
| `region`, `zone` | `europe-west3`, `europe-west3-a` | location |
| `node_machine_type` | `e2-standard-2` | node size |
| `node_min_count`, `node_max_count` | 2, 3 | node pool size |
| `master_authorized_cidrs` | `[]` | who can reach the Kubernetes API |
| `backup_retention_days` | 14 | backup lifecycle rule |

## Known limits

- The Kubernetes API endpoint is public but needs Google credentials. GitHub-hosted runners have no fixed address, so `master_authorized_cidrs` has to stay wide enough for CD or CD has to run another way.
- Trivy reports two MEDIUM findings that are not blocking: the node service account (it is set, Trivy cannot resolve the reference) and no network policy yet.
