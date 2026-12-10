# 0004. Deploy through SSM with short-lived lab credentials

Status: accepted

## Context
The lab cannot create an OIDC role for GitHub, and nodes have no public address.

## Decision
The workflow runs commands on the server with SSM Run Command. Before a deploy
the lab's session credentials are stored as GitHub secrets; they expire with the
session.

## Alternatives
- Self-hosted runner on the server node: no credentials in GitHub, but a public
  repository can then reach the node through a workflow.
- SSH with a key: needs an open port and a long-lived key.

## Consequences
Known limitation: a deploy needs fresh credentials from the running lab.
