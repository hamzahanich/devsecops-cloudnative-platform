#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=test-zero-trust
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

assert_denied() {
  local expected_policy="$1"
  local description="$2"
  local output
  if output="$(kubectl apply --dry-run=server -n "$NAMESPACE" -f - 2>&1)"; then
    echo "[FAIL] $description was admitted."
    return 1
  fi
  if grep -Fq -- "$expected_policy" <<<"$output"; then
    echo "[PASS] $description was rejected by Kyverno ($expected_policy)."
  else
    echo "[FAIL] $description did not produce the expected Kyverno denial ($expected_policy)."
    printf '%s\n' "$output"
    return 1
  fi
}

echo "=== Kyverno admission checks: Pod and Deployment requests ==="

echo "--- Root Pod and Deployment templates are denied ---"
assert_denied disallow-root-user "Root Pod" <<'EOF'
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
assert_denied disallow-root-user "Root Deployment template" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: bad-root-deployment
spec:
  replicas: 1
  selector:
    matchLabels:
      app: bad-root
  template:
    metadata:
      labels:
        app: bad-root
    spec:
      containers:
        - name: app
          image: alpine:3.19.1
          securityContext:
            runAsNonRoot: false
            runAsUser: 0
EOF

echo "--- Writable root filesystem is denied ---"
assert_denied readonly-root-filesystem "Writable root filesystem" <<'EOF'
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
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: false
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF

echo "--- Missing capability drop and privilege-escalation opt-in are denied ---"
assert_denied drop-all-capabilities "Container without drop: ALL" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: bad-capabilities-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: alpine:3.19.1
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: false
EOF
assert_denied disallow-privilege-escalation "Privilege escalation enabled" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: bad-escalation-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: alpine:3.19.1
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: true
        capabilities:
          drop: ["ALL"]
EOF

echo "--- Mutable latest tag is denied ---"
assert_denied disallow-latest-tag "Latest image tag" <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: bad-tag-pod
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
    - name: app
      image: alpine:latest
      securityContext:
        runAsNonRoot: true
        runAsUser: 10001
        readOnlyRootFilesystem: true
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
EOF

echo "--- A compliant Deployment template is admitted ---"
kubectl apply --dry-run=server -n "$NAMESPACE" -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: compliant-deployment
spec:
  replicas: 1
  selector:
    matchLabels:
      app: compliant
  template:
    metadata:
      labels:
        app: compliant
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
echo "[PASS] Compliant Deployment template was admitted."

echo "--- A compliant Pod is admitted and becomes Ready ---"
kubectl apply -n "$NAMESPACE" -f - <<'EOF'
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
