# 0003. Secrets copied from Secrets Manager by a script

Status: accepted

## Context
Values must not be in git, images or Terraform state.

## Decision
`ops/sync-secrets.sh` creates Kubernetes Secrets from AWS Secrets Manager; pods
mount them as files. It runs on the server node with the instance role.

## Alternatives
- External Secrets Operator: refreshes by itself, but is one more component.
- Secrets Store CSI driver: more moving parts on k3s.

## Consequences
Rotation needs a command (`ops/rotate-db-password.sh`), it is not automatic.
