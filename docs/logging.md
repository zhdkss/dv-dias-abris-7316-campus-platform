# Logging

The app writes one JSON object per line with a `request_id` (from the
`x-request-id` header or generated) and replaces known secret values with `***`.
Fluent Bit runs on every node, reads the logs of the namespace `campus`, adds pod
metadata and sends them to the CloudWatch log group
`/dv-dias-abris-7316/campus`. Retention is 30 days (`terraform/storage.tf`):
enough to look back over the project period without paying for old logs.

## Trace one request

    curl -H "x-request-id: trace-7316-demo" http://<load balancer>/api/items
    aws logs filter-log-events --log-group-name /dv-dias-abris-7316/campus \
      --filter-pattern '"trace-7316-demo"'

Result: [logs.txt](evidence/aws/logs.txt).
