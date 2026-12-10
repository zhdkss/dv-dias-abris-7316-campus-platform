# Secrets

Terraform creates empty secrets in Secret Manager, so no value is in git or in
the Terraform state. `ops/sync-secrets.sh` copies them into Kubernetes Secrets;
the pods read them as files.

    ops/sync-secrets.sh --init <project>     # first time
    ops/rotate-db-password.sh <project>      # rotate the app's database password

Tested on a local k3s with a stand-in `gcloud` that kept the values in local
files: sync created the four Secrets, and rotation changed the password of
`app_rw` while the app answered 200 afterwards. Not yet run against the real
Secret Manager.
