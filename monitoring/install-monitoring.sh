#!/usr/bin/env bash
set -euo pipefail

echo "=== Deploying optional Prometheus and Grafana metrics ==="
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update prometheus-community
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --create-namespace \
  -f "$(dirname "$0")/prometheus/values-prometheus.yaml"

echo "[OK] Optional metrics stack deployed. No custom security alert rules are installed."
echo "Port-forward Grafana: kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80"
