# 0004. GitHub signs in with OIDC and reaches the API by its DNS endpoint

Status: accepted

## Context
CI must deploy without long-lived keys. GitHub-hosted runners have no fixed address.

## Decision
Workload Identity Federation limited to this repository, and the GKE DNS-based
endpoint, which checks IAM. The IP endpoint keeps its authorized networks list.

## Alternatives
- Service account key in GitHub secrets: a long-lived key.
- Open the IP endpoint to 0.0.0.0/0.
- Self-hosted runner inside the VPC: one more VM.

## Consequences
Anyone with IAM rights on the project can reach the API from anywhere, so IAM is
the boundary.
