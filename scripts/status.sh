#!/usr/bin/env bash
set -euo pipefail

echo "=== Kubernetes security demo status ==="
echo
echo "[1] Nodes"
kubectl get nodes -o wide
echo
echo "[2] Tetragon and observation policies"
kubectl get daemonset -n kube-system tetragon 2>/dev/null || echo "[WARN] Tetragon DaemonSet not found."
kubectl get tracingpolicies.cilium.io 2>/dev/null || echo "[WARN] TracingPolicies not found."
echo
echo "[3] Kyverno and policies"
kubectl get pods -n kyverno 2>/dev/null || echo "[WARN] Kyverno Pods not found."
kubectl get validatingpolicies.policies.kyverno.io,imagevalidatingpolicies.policies.kyverno.io 2>/dev/null || echo "[WARN] Kyverno policies not found."
echo
echo "[4] Suricata IDS"
kubectl get daemonset,pods -n kube-system -l app.kubernetes.io/name=suricata -o wide 2>/dev/null || echo "[WARN] Suricata sensor not found."
echo "EVE JSON is stored at /var/log/suricata/eve.json on each node."
echo
echo "[5] Default-deny networking"
kubectl get networkpolicies -n secured-apps 2>/dev/null || echo "[INFO] secured-apps NetworkPolicies not active."
echo
echo "[6] Supply-chain tools"
for tool in docker trivy syft cosign; do
  if command -v "$tool" >/dev/null 2>&1; then echo "[OK] $tool available"; else echo "[INFO] $tool not installed locally"; fi
done
echo
echo "[7] Optional monitoring"
kubectl get pods -n monitoring 2>/dev/null || echo "[INFO] Prometheus/Grafana not installed."
echo
echo "=== Status complete (health output is not a functional test) ==="
