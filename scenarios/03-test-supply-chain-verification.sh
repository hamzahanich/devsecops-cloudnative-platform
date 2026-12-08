#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="secured-apps"
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete pod unsigned-image-pod -n "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

echo "=== [Scenario 3] Unsigned Image Admission Test ==="
if cat <<EOF | kubectl apply -n "$NAMESPACE" -f - 2>&1 | grep -q -E "verify-image-signature|validation error"; then
apiVersion: v1
kind: Pod
metadata:
  name: unsigned-image-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: docker.io/library/alpine:3.19.1
      securityContext:
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF
  echo "[PASS] Admission returned a signature-related denial."
else
  echo "[FAIL] Unsigned image was admitted or no signature-related denial was returned."
  exit 1
fi
