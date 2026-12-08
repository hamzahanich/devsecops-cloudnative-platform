#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-zero-trust"
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

echo "=== [Scenario 2] Kyverno Admission Tests ==="

echo "--- Test 2A: Reject a root container ---"
if cat <<EOF | kubectl apply -n "$NAMESPACE" -f - 2>&1 | grep -q "disallow-root-user"; then
apiVersion: v1
kind: Pod
metadata:
  name: bad-root-pod
spec:
  containers:
    - name: app
      image: alpine:3.19.1
      securityContext:
        runAsNonRoot: false
        runAsUser: 0
EOF
  echo "[PASS] Kyverno rejected the root container."
else
  echo "[FAIL] Root container was admitted or the expected Kyverno denial was absent."
  exit 1
fi

echo "--- Test 2B: Reject a writable root filesystem ---"
if cat <<EOF | kubectl apply -n "$NAMESPACE" -f - 2>&1 | grep -q "readonly-root-filesystem"; then
apiVersion: v1
kind: Pod
metadata:
  name: bad-fs-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: alpine:3.19.1
      securityContext:
        readOnlyRootFilesystem: false
EOF
  echo "[PASS] Kyverno rejected the writable root filesystem."
else
  echo "[FAIL] Writable root filesystem was admitted or the expected Kyverno denial was absent."
  exit 1
fi

echo "--- Test 2C: Reject the latest tag ---"
if cat <<EOF | kubectl apply -n "$NAMESPACE" -f - 2>&1 | grep -q "disallow-latest-tag"; then
apiVersion: v1
kind: Pod
metadata:
  name: bad-tag-pod
spec:
  containers:
    - name: app
      image: nginx:latest
EOF
  echo "[PASS] Kyverno rejected the latest tag."
else
  echo "[FAIL] Latest tag was admitted or the expected Kyverno denial was absent."
  exit 1
fi

echo "--- Test 2D: Admit a compliant Pod ---"
if ! cat <<EOF | kubectl apply -n "$NAMESPACE" -f -; then
apiVersion: v1
kind: Pod
metadata:
  name: compliant-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: alpine:3.19.1
      command: ["sleep", "3600"]
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF
  echo "[FAIL] Compliant Pod was rejected."
  exit 1
fi
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready pod/compliant-pod --timeout=60s
echo "[PASS] Compliant Pod was admitted and became Ready."
