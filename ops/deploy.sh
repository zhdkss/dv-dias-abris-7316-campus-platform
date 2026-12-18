#!/usr/bin/env bash
# Deploys image TAG to the cluster. Runs on the k3s server node (use
# ops/aws-run.sh from your machine). Rolls back if the rollout fails.
set -euo pipefail

usage() {
  echo "usage: $0 IMAGE_TAG" >&2
}

case "${1:-}" in
  -h | --help)
    usage
    exit 0
    ;;
  "" | -*)
    usage
    exit 2
    ;;
esac
tag=$1
[[ $tag =~ ^[A-Za-z0-9._-]+$ ]] || {
  echo "deploy: bad image tag" >&2
  exit 1
}

cd "$(dirname "$0")/.."
export KUBECONFIG="${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"
account=$(aws sts get-caller-identity --query Account --output text)
registry="$account.dkr.ecr.ap-southeast-2.amazonaws.com/dv-dias-abris-7316-campus-app"

# Fill in the placeholders in a copy, so the checkout stays clean.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R k8s ops "$tmp/"
sed -i "s|REPLACE_WITH_REGISTRY|$registry|; s|REPLACE_WITH_ACCOUNT|$account|; s|newTag: .*|newTag: \"$tag\"|" \
  "$tmp"/k8s/overlays/aws/*.yaml

/usr/local/bin/ecr-pull-secret
kubectl apply -k "$tmp/k8s/overlays/aws"
kubectl apply -k "$tmp/k8s/monitoring"
kubectl apply -k "$tmp/k8s/logging/aws"

if ! kubectl -n campus rollout status deployment/app --timeout=600s; then
  kubectl -n campus rollout undo deployment/app
  echo "deploy: rollout failed, rolled back" >&2
  exit 1
fi
echo "deployed $tag"
