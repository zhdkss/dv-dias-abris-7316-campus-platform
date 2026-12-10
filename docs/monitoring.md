# Monitoring

Prometheus, Grafana and node-exporter run in the namespace `monitoring`
(`kubectl apply -k k8s/monitoring`); the MySQL exporter runs next to the
database. Nothing is exposed outside the cluster:

    ops/tunnel.sh grafana        # http://localhost:3000
    ops/tunnel.sh prometheus     # http://localhost:9090

Sign in as `admin` with the secret `dv-dias-abris-7316-grafana-admin-password`. The RED
dashboard is [red-dashboard.json](../k8s/monitoring/files/red-dashboard.json).

| Alert | Condition | For |
|---|---|---|
| HighErrorRate | 5xx above 5% of requests | 2 min |
| HighLatencyP95 | p95 above 400 ms | 2 min |
| DatabaseDown | MySQL does not answer | 1 min |
| AppDown | no app pod can be scraped | 1 min |

Alerts are shown in Prometheus (page /alerts). There is no Alertmanager, so no
notification is sent.

## Drill: HighErrorRate (AWS, 2026-12-10)

1. Broke the app: `RENAME TABLE items TO items_off`; the API returned 500.
2. Sent load for 280 s. `HighErrorRate` fired at 100%
   ([output](evidence/aws/alert.txt)).
3. Repaired with `RENAME TABLE items_off TO items`; 200 again.

What the first attempt showed: `/metrics` counts the rows of the table, so it
failed too, Prometheus lost the app and only `AppDown` fired. The endpoint now
survives that (`app/main.py`, covered by a test).
