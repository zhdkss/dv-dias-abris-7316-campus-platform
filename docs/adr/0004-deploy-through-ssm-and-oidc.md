# 0004. Deploy through SSM with a GitHub OIDC role

Status: accepted (in the Learner Lab the workflow used short-lived lab keys
stored as secrets; replaced on 2026-12-15)

## Context
Nodes have no public address and no SSH. GitHub Actions must push images and
start a deploy without long-lived keys.

## Decision
The workflow assumes the role `dv-dias-abris-7316-github-deploy` through GitHub
OIDC. The role trusts only this repository's `main` branch, `v*` tags and the
`dev`/`prod` environments. It may push to the project's ECR repository and run
`AWS-RunShellScript` on the server instance; the deploy runs `ops/deploy.sh`
there through SSM Run Command.

## Alternatives
- Access keys of an IAM user in GitHub secrets: long-lived, must be rotated.
- Self-hosted runner on the server node: a public repository could reach the node.
- SSH with a key: needs an open port and a long-lived key.

## Consequences
No AWS keys are stored in GitHub. The role ARN is a repository variable
(`AWS_ROLE_ARN`), not a secret.
