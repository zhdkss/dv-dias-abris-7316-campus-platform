# 0001. AWS Learner Lab with k3s on two EC2 instances

Status: accepted (replaces an earlier plan to use GKE)

## Context
The variant asks for managed Kubernetes if credits are available, otherwise k3s
on two nodes. The GCP account required a prepayment.

## Decision
AWS Academy Learner Lab, k3s with one server and one agent in a private subnet.

## Alternatives
- GKE: needs a prepayment.
- EKS in the lab: the control plane alone would use much of the 50 USD budget.
- A rented server outside AWS and GCP: not an allowed track.

## Consequences
No IAM roles can be created, so nodes use `LabInstanceProfile`. Volumes are local
disks, so the databases are pinned to the server node and only the agent can be
drained. One server node is a single point of failure.
