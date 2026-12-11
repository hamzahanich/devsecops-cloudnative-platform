#!/usr/bin/env bash
set -euo pipefail

NAMESPACE=tetragon-test
POD=tetragon-policy-test
POLICY=detect-sensitive-file-access

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
cleanup() {
  kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "=== Tetragon sensitive-file observation test ==="
# This isolated root test Pod opens only its own /etc/shadow. It has no host
# mounts; the namespace is exempted from Kyverno because UID 0 is required.
kubectl run "$POD" \
  --namespace "$NAMESPACE" \
  --image=alpine:3.19.1 \
  --restart=Never \
  --overrides='{
    "spec": {
      "containers": [{
        "name": "test",
        "image": "alpine:3.19.1",
        "command": ["sleep", "3600"],
        "securityContext": {
          "runAsUser": 0,
          "readOnlyRootFilesystem": true,
          "allowPrivilegeEscalation": false,
          "capabilities": {"drop": ["ALL"]}
        }
      }]
    }
  }'
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready "pod/$POD" --timeout=120s

START_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
kubectl exec -n "$NAMESPACE" "$POD" -- head -c 0 /etc/shadow >/dev/null
FOUND_EVENT=false
for _ in $(seq 1 15); do
  EVENT_LOGS="$(kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --timestamps --since-time="$START_TIME" 2>&1 || true)"
  if [[ "$EVENT_LOGS" == *"$POLICY"* && "$EVENT_LOGS" == *"$POD"* ]]; then
    FOUND_EVENT=true
    break
  fi
  sleep 2
done
if [ "$FOUND_EVENT" = true ]; then
  echo "[PASS] Tetragon exported the $POLICY event for $POD."
else
  echo "[FAIL] No $POLICY event for $POD appeared in the Tetragon exporter."
  printf '%s\n' "$EVENT_LOGS" | tail -20
  exit 1
fi

echo "[INFO] The four policies are observational. This test does not claim SIGKILL or successful privilege escalation."
