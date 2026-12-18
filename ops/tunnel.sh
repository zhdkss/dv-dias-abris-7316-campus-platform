#!/usr/bin/env bash
# Opens Grafana (localhost:3000) or Prometheus (localhost:9090) through SSM.
# Nothing is exposed to the internet. Stop with Ctrl+C.
set -euo pipefail

export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-ap-southeast-2}"
usage() {
  echo "usage: $0 grafana|prometheus" >&2
}

case "${1:-}" in
  grafana) port=3000 ;;
  prometheus) port=9090 ;;
  *)
    usage
    exit 2
    ;;
esac

here=$(cd "$(dirname "$0")" && pwd)
ip=$("$here/aws-run.sh" "kubectl -n monitoring get svc $1 -o jsonpath='{.spec.clusterIP}'" | tr -d '[:space:]')
id=$(aws ec2 describe-instances \
  --filters Name=tag:Name,Values=dv-dias-abris-7316-server Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
echo "open http://localhost:$port"
aws ssm start-session --target "$id" --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "host=$ip,portNumber=$port,localPortNumber=$port"
