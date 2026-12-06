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

The Secret is created outside git: `ops/local-secrets.sh` for tests, External Secrets Operator from Secret Manager in the cloud.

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

The database and ClickHouse manifests come with their own change.
