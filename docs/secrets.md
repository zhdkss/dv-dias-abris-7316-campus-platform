# Secrets

Terraform creates empty secrets in AWS Secrets Manager, so no value is in git or
in the Terraform state. `ops/sync-secrets.sh` runs on the server node with the
instance role, copies them into Kubernetes Secrets, and the pods read them as
files.

    ops/aws-run.sh 'bash ops/sync-secrets.sh --init'   # first time
    ops/aws-run.sh 'bash ops/rotate-db-password.sh'    # rotate app_rw

Rotation run on 2026-12-10: new version in Secrets Manager, synced, applied in
MySQL, app restarted, API 200 ([output](evidence/aws/secrets.txt)).

The k3s join token is the one secret created by Terraform; it is in the local
state file, which is not committed.
