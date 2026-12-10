# Logging

The app writes one JSON object per line with a `request_id` (taken from the
`x-request-id` header or generated), and replaces known secret values with
`***`. Fluent Bit runs on every node, reads the logs of the namespace `campus`,
adds pod metadata and ships them.

    kubectl apply -k k8s/logging/gke     # Cloud Logging
    kubectl apply -k k8s/logging/local   # prints to its own stdout

Retention in Cloud Logging is 30 days (`terraform/logging.tf`).

## Trace one request

    curl -H "x-request-id: trace-7316-demo" http://<ingress>/api/items
    gcloud logging read 'jsonPayload.request_id="trace-7316-demo"' --limit 5

Local result: [log-trace-local.json](evidence/log-trace-local.json). The Cloud
Logging query has not been run yet (needs the GCP project).
