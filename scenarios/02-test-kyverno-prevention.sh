#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-zero-trust"
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

assert_denied() {
  local expected_policy="$1"
  local description="$2"
  local manifest
  local output

  manifest="$(cat)"
  if output="$(printf '%s\n' "$manifest" | kubectl apply --dry-run=server -n "$NAMESPACE" -f - 2>&1)"; then
    echo "[FAIL] $description was admitted."
    return 1
  fi

  if grep -Fq -- "$expected_policy" <<<"$output"; then
    echo "[PASS] $description was rejected by Kyverno."
  else
    echo "[FAIL] $description did not produce the expected Kyverno denial ($expected_policy)."
    printf '%s\n' "$output"
    return 1
  fi
}

echo "=== [Scenario 2] Kyverno Admission Tests ==="

echo "--- Test 2A: Reject a root container ---"
assert_denied "disallow-root-user" "Root container" <<'EOF'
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

echo "--- Test 2B: Reject a writable root filesystem ---"
assert_denied "readonly-root-filesystem" "Writable root filesystem" <<'EOF'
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

echo "--- Test 2C: Reject the latest tag ---"
assert_denied "disallow-latest-tag" "Latest image tag" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: bad-tag-pod
spec:
  containers:
    - name: app
      image: nginx:latest
EOF

echo "--- Test 2D: Admit a compliant Pod ---"
cat <<'EOF' | kubectl apply -n "$NAMESPACE" -f -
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

kubectl wait --namespace "$NAMESPACE" --for=condition=Ready pod/compliant-pod --timeout=120s
echo "[PASS] Compliant Pod was admitted and became Ready."
