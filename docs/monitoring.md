# Monitoring

Prometheus, Grafana and node-exporter run in the namespace `monitoring`
(`kubectl apply -k k8s/monitoring`); the MySQL exporter runs next to the
database. Nothing is exposed outside the cluster:

    kubectl -n monitoring port-forward svc/grafana 3000:3000

Sign in as `admin` with the password from the Secret `grafana-admin`. The RED
dashboard is [red-dashboard.json](../k8s/monitoring/files/red-dashboard.json).

| Alert | Condition | For |
|---|---|---|
| HighErrorRate | 5xx above 5% of requests | 2 min |
| HighLatencyP95 | p95 above 400 ms | 2 min |
| DatabaseDown | MySQL does not answer | 1 min |
| AppDown | no app pod can be scraped | 1 min |

Alerts are shown in Prometheus (`svc/prometheus`, page /alerts). There is no
Alertmanager, so no notification is sent.

## Drill: HighErrorRate (local k3s, 2026-12-09)

1. Broke the app: `REVOKE SELECT ON campus.* FROM 'app_rw'@'%'`.
2. Sent requests to `/api/items`; they returned 500.
3. The alert went pending, then firing with 50% errors
   ([API output](evidence/alert-fired-local.json)).
4. Repaired: `kubectl -n campus exec mysql-0 -- /config/roles.sh`; 200 again.

Lesson: the readiness probe only pings the database, so pods stayed Ready while
every query failed. The error-rate alert is what catches this.
