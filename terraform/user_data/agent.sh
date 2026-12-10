#!/bin/bash
# Bootstrap of the k3s agent node, run once by cloud-init.
set -euo pipefail

# Wait for the server; the installer itself also retries.
for _ in $(seq 1 60); do
  curl -ksf --max-time 3 "https://${server_ip}:6443/ping" && break
  sleep 10
done

curl -sfL https://get.k3s.io |
  INSTALL_K3S_VERSION="${k3s_version}" INSTALL_K3S_SKIP_SELINUX_RPM=true \
    K3S_URL="https://${server_ip}:6443" K3S_TOKEN="${token}" sh -s - agent
