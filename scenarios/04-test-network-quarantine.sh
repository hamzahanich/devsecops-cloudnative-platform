#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-network-quarantine"
POD="test-isolated-workload"
DIR="$(dirname "$0")/.."
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

for policy in \
  network-security/default-deny-all.yaml \
  network-security/allow-dns-and-monitoring.yaml \
  network-security/auto-quarantine/quarantine-networkpolicy.yaml; do
  sed "s/namespace: secured-apps/namespace: $NAMESPACE/" "$DIR/$policy" | kubectl apply -f -
done

cat <<EOF | kubectl apply -n "$NAMESPACE" -f -
apiVersion: v1
kind: Pod
metadata:
  name: $POD
  labels:
    app: secured-app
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
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready "pod/$POD" --timeout=120s

echo "--- Phase 1: DNS works before quarantine ---"
if ! kubectl exec -n "$NAMESPACE" "$POD" -- nslookup -timeout=3 kubernetes.default.svc.cluster.local >/dev/null 2>&1; then
  echo "[FAIL] DNS did not work before quarantine; cannot use it as a before/after control."
  exit 1
fi

echo "--- Phase 2: Apply the controller quarantine label ---"
python3 "$DIR/network-security/auto-quarantine/quarantine-controller.py" --test-trigger "$POD" "$NAMESPACE"
LABEL="$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.metadata.labels.security-status}')"
if [ "$LABEL" != "quarantined" ]; then
  echo "[FAIL] Expected quarantine label, got '$LABEL'."
  exit 1
fi
echo "[PASS] Pod has security-status=quarantined."

echo "--- Phase 3: DNS is blocked after quarantine ---"
if kubectl exec -n "$NAMESPACE" "$POD" -- nslookup -timeout=3 kubernetes.default.svc.cluster.local >/dev/null 2>&1; then
  echo "[FAIL] DNS still works; the quarantine policy did not block this egress path."
  exit 1
fi
echo "[PASS] DNS query failed after quarantine."
