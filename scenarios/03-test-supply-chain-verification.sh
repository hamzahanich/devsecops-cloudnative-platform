#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=secured-apps
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
echo "=== Cosign signature admission test ==="

UNSIGNED_IMAGE=ghcr.io/hamzahanich/devsecops-cloudnative-platform/secured-app:unsigned
manifest="$(cat <<EOF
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
      image: $UNSIGNED_IMAGE
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF
)"

if output="$(printf '%s\n' "$manifest" | kubectl apply --dry-run=server -n "$NAMESPACE" -f - 2>&1)"; then
  echo "[FAIL] Unsigned project image was admitted."
  exit 1
elif grep -Eqi "verify-image-signature|signature|attestor" <<<"$output"; then
  echo "[PASS] Kyverno denied the unsigned project image."
else
  echo "[FAIL] The request failed without a signature-related denial."
  printf '%s\n' "$output"
  exit 1
fi

if printenv SIGNED_IMAGE >/dev/null 2>&1; then
  SIGNED_IMAGE="$(printenv SIGNED_IMAGE)"
  echo "[INFO] Checking signed image from the configured CI run."
  sed "s|$UNSIGNED_IMAGE|$SIGNED_IMAGE|" <<<"$manifest" |
    kubectl apply --dry-run=server -n "$NAMESPACE" -f -
  echo "[PASS] Kyverno admitted the supplied signed image."
else
  echo "[INFO] Set SIGNED_IMAGE to a published main-branch CI image to test the positive signature path."
fi
