# 0004. Deploy through SSM with a GitHub OIDC role

Status: accepted (in the Learner Lab the workflow used short-lived lab keys
stored as secrets; replaced on 2026-12-15)

## Context
Nodes have no public address and no SSH. GitHub Actions must push images and
start a deploy without long-lived keys.

## Decision
The workflow assumes the role `dv-dias-abris-7316-github-deploy` through GitHub
OIDC. The role trusts only this repository's `main` branch, `v*` tags and the
`dev`/`prod` environments. It may push to the project's ECR repository and start an SSM session
(`AWS-StartInteractiveCommand`) on the server instance; `ops/aws-run.sh` runs
`ops/deploy.sh` there and reads the exit code from the session output.

SSM Run Command was used first. On 2026-12-17 the account started to fail every
Run Command with `AccessDenied` before it reached the instance (also for new
instances and own documents), while Session Manager kept working, so the
scripts moved to sessions.

## Alternatives
- Access keys of an IAM user in GitHub secrets: long-lived, must be rotated.
- Self-hosted runner on the server node: a public repository could reach the node.
- SSH with a key: needs an open port and a long-lived key.

## Consequences
No AWS keys are stored in GitHub. The role ARN is a repository variable
(`AWS_ROLE_ARN`), not a secret.
