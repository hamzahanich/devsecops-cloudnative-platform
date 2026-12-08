#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-runtime-security"
POD="attacker-pod"

echo "=== [Scenario 1] Tetragon Runtime Event Test ==="
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
trap 'kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true' EXIT

kubectl run "$POD" \
  --namespace "$NAMESPACE" \
  --image=alpine:3.19.1 \
  --restart=Never \
  --overrides='{
    "spec": {
      "securityContext": {"runAsNonRoot": true, "runAsUser": 10001},
      "containers": [{
        "name": "attacker-pod",
        "image": "alpine:3.19.1",
        "command": ["sleep", "3600"],
        "securityContext": {
          "runAsNonRoot": true,
          "runAsUser": 10001,
          "readOnlyRootFilesystem": true,
          "allowPrivilegeEscalation": false,
          "capabilities": {"drop": ["ALL"]}
        }
      }]
    }
  }'
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready "pod/$POD" --timeout=60s

echo "--- Test 1A: Observe a denied sensitive-file access attempt ---"
START_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
kubectl exec -n "$NAMESPACE" "$POD" -- cat /etc/shadow >/dev/null 2>&1 || true
FOUND_EVENT=false
for _ in $(seq 1 15); do
  if kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --timestamps --since-time="$START_TIME" |
      grep -F "$POD" | grep -Fq "/etc/shadow"; then
    FOUND_EVENT=true
    break
  fi
  sleep 2
done
if [ "$FOUND_EVENT" = true ]; then
  echo "[PASS] Recent Tetragon output contains both the test Pod and sensitive path."
else
  echo "[FAIL] No matching /etc/shadow event for $POD appeared within 30 seconds."
  kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --timestamps --since-time="$START_TIME" || true
  exit 1
fi

echo "[INFO] SIGKILL behavior for suspicious execs requires a separate image containing a matching executable; this scenario does not claim that test passed."
