#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
kubectl apply -f "$BASE_DIR/suricata/k8s/daemonset.yaml"
kubectl rollout status daemonset/suricata -n kube-system --timeout=180s
echo "[OK] Suricata IDS is ready. EVE JSON: /var/log/suricata/eve.json on each K3s node."
