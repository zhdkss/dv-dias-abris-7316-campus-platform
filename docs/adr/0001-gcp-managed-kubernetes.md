# 0001. GCP with a zonal GKE cluster

Status: accepted

## Context
The variant asks for managed Kubernetes if credits are available, with a node
failure drill.

## Decision
GKE, zonal, two e2-standard-2 nodes, autoscaling to three.

## Alternatives
- AWS Learner Lab with EKS: roles are fixed and ECR is read-only for the lab role.
- Self-managed k3s on two VMs: cheaper, but more to operate.

## Consequences
New accounts get trial credit. A zonal cluster survives the loss of a node, not
of the zone.
