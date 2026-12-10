#!/bin/bash
# Bootstrap of the k3s server node, run once by cloud-init.
set -euo pipefail

dnf install -y git

curl -sfL https://get.k3s.io |
  INSTALL_K3S_VERSION="${k3s_version}" INSTALL_K3S_SKIP_SELINUX_RPM=true K3S_TOKEN="${token}" \
    sh -s - server --write-kubeconfig-mode 600

# k3s cannot sign in to ECR by itself. A pull Secret is refreshed from the
# instance role every 6 hours (ECR tokens live 12 hours).
cat >/usr/local/bin/ecr-pull-secret <<'SCRIPT'
#!/bin/bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
account=$(aws sts get-caller-identity --query Account --output text)
registry="$account.dkr.ecr.${region}.amazonaws.com"
kubectl create namespace campus --dry-run=client -o yaml | kubectl apply -f - >/dev/null
kubectl -n campus create secret docker-registry ecr-pull --docker-server="$registry" \
  --docker-username=AWS --docker-password="$(aws ecr get-login-password --region ${region})" \
  --dry-run=client -o yaml | kubectl apply -f -
SCRIPT
chmod +x /usr/local/bin/ecr-pull-secret

cat >/etc/systemd/system/ecr-pull-secret.service <<'UNIT'
[Unit]
Description=Refresh the ECR pull secret
After=k3s.service
[Service]
Type=oneshot
ExecStart=/usr/local/bin/ecr-pull-secret
Restart=on-failure
RestartSec=30
UNIT
cat >/etc/systemd/system/ecr-pull-secret.timer <<'UNIT'
[Unit]
Description=Refresh the ECR pull secret every 6 hours
[Timer]
OnBootSec=1min
OnUnitActiveSec=6h
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now ecr-pull-secret.timer
