#!/usr/bin/env bash
# Runs a command on the k3s server node through SSM (no SSH), inside a checkout
# of this repository at REF (default main). Needs AWS credentials.
#   ops/aws-run.sh 'kubectl get nodes'
#   REF=<commit> ops/aws-run.sh 'ops/deploy.sh <tag>'
set -euo pipefail

REPO="https://github.com/zhdkss/dv-dias-abris-7316-campus-platform.git"
REF="${REF:-main}"
REGION="${AWS_REGION:-ap-southeast-2}"
# The AWS CLI on Windows would otherwise fail on non-ASCII output.
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8 AWS_CLI_OUTPUT_ENCODING=utf-8

usage() {
  echo "usage: $0 'command'" >&2
}

[ "$#" -eq 1 ] || {
  usage
  exit 2
}
[[ $REF =~ ^[A-Za-z0-9._/-]+$ ]] || {
  echo "aws-run: bad REF" >&2
  exit 1
}

id=$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Name,Values=dv-dias-abris-7316-server Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[ "$id" != None ] || {
  echo "aws-run: the server instance is not running" >&2
  exit 1
}

script="set -e
export HOME=/root KUBECONFIG=/etc/rancher/k3s/k3s.yaml PATH=\$PATH:/usr/local/bin TERM=dumb PAGER=cat GIT_PAGER=cat
[ -d /opt/campus ] || git clone -q $REPO /opt/campus
cd /opt/campus
git fetch -q --tags --force origin
git checkout -qf $REF
if git symbolic-ref -q HEAD >/dev/null; then git reset -q --hard origin/$REF; fi
$1"

# Session Manager runs the command as ssm-user; the script goes to root's bash.
# (Run Command was blocked for this account, see docs/adr/0004.) A session does
# not return the exit code, so the script prints it as the last line.
params=$(SCRIPT="$script" python3 -c 'import base64,json,os
b=base64.b64encode(os.environ["SCRIPT"].encode()).decode()
print(json.dumps({"command":["echo %s | base64 -d | sudo bash 2>&1; c=$?; echo; echo __AWS_RUN_EXIT=$c" % b]}))')

out=$(mktemp)
trap 'rm -f "$out"' EXIT
# The plugin ends the session when its stdin closes, so stdin stays open.
exec 3< <(sleep 3600)
keep=$!
trap 'rm -f "$out"; kill "$keep" 2>/dev/null || true' EXIT
aws ssm start-session --region "$REGION" --target "$id" \
  --document-name AWS-StartInteractiveCommand --parameters "$params" <&3 |
  tr -d '\r' | sed 's/\x1b\[[0-9;?]*[A-Za-z=>]//g; s/\x1b[=>]//g' | tee "$out" |
  grep -vE '^(Starting session with SessionId|Exiting session with sessionId|__AWS_RUN_EXIT=)' || true

code=$(grep -o '__AWS_RUN_EXIT=[0-9]*' "$out" | tail -1 | cut -d= -f2)
[ "$code" = 0 ] || {
  echo "aws-run: command finished with status ${code:-unknown}" >&2
  exit 1
}
