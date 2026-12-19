#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
echo "=== Deploying the Kubernetes security demo ==="

if ! command -v kubectl >/dev/null 2>&1 || ! kubectl get nodes >/dev/null 2>&1; then
  echo "[INFO] Installing K3s."
  bash "$BASE_DIR/cluster/install-k3s.sh"
else
  echo "[INFO] Existing Kubernetes cluster detected."
fi

if ! command -v helm >/dev/null 2>&1; then
  echo "[INFO] Installing Helm."
  curl -s https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

bash "$BASE_DIR/ebpf-tetragon/install-tetragon.sh"
bash "$BASE_DIR/kyverno/install-kyverno.sh"
kubectl create namespace secured-apps --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f "$BASE_DIR/network-security/default-deny-all.yaml"
kubectl apply -f "$BASE_DIR/network-security/allow-dns-and-monitoring.yaml"
bash "$BASE_DIR/suricata/install-suricata.sh"

echo "[OK] Core components deployed. Prometheus/Grafana remain optional; see 'make monitoring'."
