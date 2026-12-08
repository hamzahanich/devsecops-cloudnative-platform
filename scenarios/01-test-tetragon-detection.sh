#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-runtime-security"
POD="attacker-pod"

echo "=== [Scenario 1] Tetragon Runtime Event Test ==="
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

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
          "readOnlyRootFilesystem": true,
          "allowPrivilegeEscalation": false,
          "capabilities": {"drop": ["ALL"]}
        }
      }]
    }
  }'
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready "pod/$POD" --timeout=60s

echo "--- Test 1A: Observe a denied sensitive-file access attempt ---"
kubectl exec -n "$NAMESPACE" "$POD" -- cat /etc/shadow >/dev/null 2>&1 || true
if kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --since=2m | grep -Fq "/etc/shadow"; then
  echo "[PASS] Tetragon output contains the sensitive-file path."
else
  echo "[FAIL] No /etc/shadow event found in recent Tetragon output."
  kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --since=2m || true
  exit 1
fi

echo "[INFO] SIGKILL behavior for suspicious execs requires a separate image containing a matching executable; this scenario does not claim that test passed."
kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null
