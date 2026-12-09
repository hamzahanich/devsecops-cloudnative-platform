#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VALUES="$REPO_ROOT/ebpf-tetragon/values-tetragon.yaml"

command -v helm >/dev/null || { echo "helm is required" >&2; exit 1; }
command -v kubectl >/dev/null || { echo "kubectl is required" >&2; exit 1; }

helm repo add cilium https://helm.cilium.io >/dev/null 2>&1 || true
helm repo update cilium

helm upgrade --install tetragon cilium/tetragon \
  --namespace kube-system \
  --values "$VALUES" \
  --set tetragon.prometheus.serviceMonitor.enabled=false

kubectl rollout status daemonset/tetragon -n kube-system --timeout=180s
echo "Tetragon JSON export is restricted to process-kprobe events for Wazuh collection."
