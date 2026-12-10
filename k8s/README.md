# Kubernetes manifests

Kustomize, plain YAML. `base/` is the app; the overlays adapt it.

| Path | What it is |
|---|---|
| `base/` | namespace `campus`, ServiceAccount, ConfigMap, Deployment (2 replicas), Service, HorizontalPodAutoscaler (CPU 50%), PodDisruptionBudget |
| `overlays/gke/` | the real platform: image from Artifact Registry, Workload Identity annotation, Google load balancer Ingress |
| `overlays/local/` | a laptop cluster for trying the manifests: SQLite per pod, local storage, Traefik Ingress |

## What the Deployment guarantees

- 2 replicas, spread over nodes; the PodDisruptionBudget keeps one running during a drain
- `requests` 100m CPU / 128Mi, `limits` 500m CPU / 256Mi; the HPA target is measured against the request
- liveness `/healthz`, readiness `/readyz`, startup `/healthz`
- rolling update with `maxUnavailable: 0`, so a ready pod is never removed before its replacement is ready
- non-root (uid 10001), read-only root filesystem, all capabilities dropped, seccomp `RuntimeDefault`
- settings from the ConfigMap `app-config`; secrets from the Secret `campus-app-secrets`, mounted as files and read through `*_FILE`

## Deploy

```bash
# local test cluster
bash ops/local-secrets.sh
kubectl apply -k k8s/overlays/local

# GKE (replace the project ID and the image tag first)
kubectl apply -k k8s/overlays/gke
```

The Secret is created outside git: `ops/local-secrets.sh` for tests, `ops/sync-secrets.sh` from Secret Manager in the cloud (docs/secrets.md).

## Roll back

```bash
kubectl -n campus rollout history deploy/app
kubectl -n campus rollout undo deploy/app
kubectl -n campus rollout status deploy/app
```

## Checks done on a local k3s (v1.31.4)

- 2/2 pods ready, `/readyz` answers, an item with `players` can be created
- `rollout restart` while a loop sent 700 requests: **0 failed**
- `rollout undo` completes
- four load pods pushed CPU to about 470% of the request: the HPA went from **2 to 6 replicas** (target 50%)

## Database: MySQL

MySQL 8.4 runs as a StatefulSet (`mysql-0`, 5Gi volume) behind the headless Service `mysql`. It is not exposed outside the cluster, the nodes have no public IP, and root can only log in inside the pod. The app waits for it in an init container.

Everything is set up by `base/mysql/roles.sh`, which runs on the first start and can be run again at any time:

```bash
kubectl -n campus exec mysql-0 -- /config/roles.sh
```

| Role | Privileges | Used by |
|---|---|---|
| `admin` | all on `campus.*` | schema changes |
| `app_rw` | `SELECT, INSERT, UPDATE, DELETE` | the app |
| `app_ro` | `SELECT` | reporting and Grafana |

The tables are created by `admin` from `base/mysql/schema.sql`, so the app needs no `CREATE` or `ALTER`.

Password policy (`validate_password` component, persisted in the data volume): minimum length 16, upper and lower case and a digit, **symbol not required** (my variant).

Passwords come from the Secret `mysql-secrets` (`root-password`, `admin-password`, `app-rw-password`, `app-ro-password`). The app's `DB_PASSWORD` is the `app-rw-password`. They must not contain `'` or `\`.

Proof, run against the running pod:

```bash
bash ops/mysql-check.sh
```

### Checked on a local k3s

`ops/mysql-check.sh` result: `app_ro` can `SELECT` but `INSERT` and `DELETE` fail with `ERROR 1142 command denied`; `app_rw` can insert and delete rows but `DROP TABLE` and `ALTER TABLE` fail with the same error; `admin` can alter the table. A 15-character password and a 16-character one without a digit or without an upper case letter are rejected; `Abcdefgh12345678` (16 characters, no symbol) is accepted. After `kubectl delete pod mysql-0` the new pod mounted the same volume and the item created through the app was still there.

## Analytics: ClickHouse

ClickHouse 25.3 runs as a StatefulSet (`clickhouse-0`, 5Gi volume) behind the headless Service `clickhouse`, not exposed outside the cluster. The app writes an event for every create, update, delete and attachment into `campus.events`. `base/clickhouse/setup.sh` runs on the first start and can be run again:

| User | Privileges | Used by |
|---|---|---|
| `admin` | everything | setup |
| `analytics` | `CREATE TABLE, INSERT, SELECT` on `campus.events` | the app |
| `analyst` | `SELECT` on `campus.events` | dashboards and queries |

Passwords come from the Secret `clickhouse-secrets`; the app gets `CLICKHOUSE_URL` in `campus-app-secrets`. The app switches analytics off if ClickHouse is missing when it starts, so the init container waits for it.

The query behind the dashboard panel, and proof of the privileges:

```bash
bash ops/clickhouse-check.sh
```

```sql
SELECT toStartOfHour(ts) AS hour, action, count() AS events
FROM campus.events GROUP BY hour, action ORDER BY hour, action;
```

Checked on a local k3s: after creating, updating and deleting a game through the app the query showed one `create`, one `update` and one `delete` event; `analyst` cannot insert and `analytics` cannot drop the table (`ACCESS_DENIED`).

## Backups and restore

The CronJob `mysql-backup` runs at `14 1 * * *` UTC. It dumps `campus` as
`app_ro` (read only) and uploads `campus-<UTC time>.sql.gz` to
`gs://dv-dias-abris-7316-backups/mysql/`. The pod uses the Kubernetes service
account `backup`, which may reach only that bucket (no key file). The bucket
deletes objects after 14 days.

| Task | Command |
|---|---|
| Run the backup now | `ops/backup.sh run` |
| Dump to a local file | `ops/backup.sh local campus.sql.gz` |
| List cloud backups | `ops/restore.sh --list gs://dv-dias-abris-7316-backups/mysql/` |
| Restore | `ops/restore.sh --yes <file or gs:// object>` |
| Check the service | `ops/healthcheck.sh --cluster http://<ingress address>` |

`restore.sh` checks that the file is complete before it touches the database.

### Checked on a local k3s

The local overlay keeps the backups on a volume instead of a bucket.

- The backup job completed and stored the file.
- Restore drill: three games added, table `items` dropped (the API answered
  500), restored from a local dump, all three games back.
- A broken file is refused; `healthcheck.sh` exits 1 when the service is down.

Not checked yet: the upload to the bucket, which needs the GCP project.
