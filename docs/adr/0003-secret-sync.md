# 0003. Secrets copied from Secret Manager by a script

Status: accepted

## Context
Values must not be in git, images or Terraform state.

## Decision
`ops/sync-secrets.sh` creates Kubernetes Secrets from Secret Manager; pods mount
them as files. The operator runs it; CI has no access to secret values.

## Alternatives
- External Secrets Operator: refreshes by itself, but is one more component with
  its own identity.
- Secret Manager CSI driver: ties the manifests to GKE.

## Consequences
Rotation needs a command (`ops/rotate-db-password.sh`), it is not automatic.
