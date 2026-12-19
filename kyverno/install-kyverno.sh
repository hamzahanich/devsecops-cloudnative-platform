#!/usr/bin/env bash
set -euo pipefail

echo "=== Deploying Kyverno Admission Controller ==="

helm repo add kyverno https://kyverno.github.io/kyverno/ >/dev/null 2>&1 || true
helm repo update kyverno

echo "[INFO] Installing Kyverno Helm chart..."
helm upgrade --install kyverno kyverno/kyverno \
  --namespace kyverno \
  --create-namespace \
  -f "$(dirname "$0")/values-kyverno.yaml"

echo "[INFO] Waiting for Kyverno admission controller deployment..."
kubectl rollout status deployment/kyverno-admission-controller -n kyverno --timeout=180s
kubectl wait pod -n kyverno \
  -l app.kubernetes.io/component=admission-controller \
  --for=condition=Ready --timeout=180s

echo "[INFO] Applying Kyverno ValidatingPolicies..."
for attempt in 1 2 3 4 5 6; do
  if kubectl apply -f "$(dirname "$0")/policies/"; then
    break
  fi
  if [ "$attempt" -eq 6 ]; then
    echo "[ERROR] Kyverno policies could not be applied after six attempts."
    exit 1
  fi
  echo "[INFO] Admission webhook not ready; retrying policy apply ($attempt/6)..."
  sleep 10
done

echo "[OK] Kyverno and Zero-Trust policies deployed."
kubectl get validatingpolicies.policies.kyverno.io,imagevalidatingpolicies.policies.kyverno.io
