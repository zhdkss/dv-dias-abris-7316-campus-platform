# 0002. MySQL and ClickHouse as StatefulSets in the cluster

Status: accepted

## Context
The assignment asks to run the databases with own roles, password policy and backups.

## Decision
One StatefulSet each with a persistent disk, reachable only inside the cluster.

## Alternatives
- Cloud SQL: easier operation and failover, but costs more and hides the policy
  and backup work. It has no ClickHouse.
- Databases on a separate VM: another machine to patch.

## Consequences
No database replication: while a database pod moves to another node, writes fail.
