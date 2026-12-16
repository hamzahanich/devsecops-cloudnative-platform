#!/usr/bin/env bash
set -euo pipefail

echo "=== Installing Hardened k3s Cluster with eBPF Support ==="

# 1. Mount bpf & debug filesystems if missing
if [ ! -d "/sys/kernel/debug" ]; then
    echo "[INFO] Mounting debugfs..."
    sudo mount -t debugfs none /sys/kernel/debug || true
fi

if [ ! -d "/sys/fs/bpf" ]; then
    echo "[INFO] Mounting bpffs..."
    sudo mount -t bpf none /sys/fs/bpf || true
fi

# 2. Configure k3s
echo "[INFO] Writing k3s configuration..."
sudo mkdir -p /etc/rancher/k3s
if [ -e /etc/rancher/k3s/config.yaml ] && ! cmp -s "$(dirname "$0")/k3s-config.yaml" /etc/rancher/k3s/config.yaml; then
    K3S_CONFIG_BACKUP="/etc/rancher/k3s/config.yaml.backup.$(date +%Y%m%d%H%M%S)"
    echo "[INFO] Preserving existing k3s config at $K3S_CONFIG_BACKUP"
    sudo cp /etc/rancher/k3s/config.yaml "$K3S_CONFIG_BACKUP"
fi
sudo cp "$(dirname "$0")/k3s-config.yaml" /etc/rancher/k3s/config.yaml

export INSTALL_K3S_EXEC="--config /etc/rancher/k3s/config.yaml"

if command -v k3s >/dev/null 2>&1; then
    echo "[INFO] k3s already present, restarting service..."
    sudo systemctl restart k3s
else
    echo "[INFO] Downloading and installing k3s..."
    curl -sfL https://get.k3s.io | sh -
fi

# 3. Kubeconfig permissions
mkdir -p "$HOME/.kube"
sudo cp /etc/rancher/k3s/k3s.yaml "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"
chmod 600 "$HOME/.kube/config"
export KUBECONFIG="$HOME/.kube/config"

echo "[INFO] Waiting for node to become Ready..."
for _ in $(seq 1 60); do
    kubectl get nodes 2>/dev/null | grep -q " Ready" && break
    sleep 3
done
if ! kubectl get nodes 2>/dev/null | grep -q " Ready"; then
    echo "[ERROR] No Ready node after 180 seconds." >&2
    exit 1
fi

echo "[OK] k3s cluster is operational."
kubectl get nodes -o wide
