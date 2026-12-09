#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-runtime-security"
POD="attacker-pod"
SENSITIVE_TOKEN="/var/run/secrets/kubernetes.io/serviceaccount/token"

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
kubectl wait --namespace "$NAMESPACE" --for=condition=Ready "pod/$POD" --timeout=120s

echo "--- Test 1A: Observe access to the temporary Pod's service-account token ---"
START_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
# The non-root test container cannot open /etc/shadow; the kernel rejects it before
# security_file_open. Read the temporary Pod's projected token to exercise the
# already-configured sensitive-path policy without printing the token.
kubectl exec -n "$NAMESPACE" "$POD" -- cat "$SENSITIVE_TOKEN" >/dev/null 2>&1 || true
FOUND_EVENT=false
for _ in $(seq 1 15); do
  EVENT_LOGS="$(kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --timestamps --since-time="$START_TIME" 2>&1 || true)"
  if [[ "$EVENT_LOGS" == *"$POD"* && "$EVENT_LOGS" == *"$SENSITIVE_TOKEN"* ]]; then
    FOUND_EVENT=true
    break
  fi
  sleep 2
done
if [ "$FOUND_EVENT" = true ]; then
  echo "[PASS] Recent Tetragon output contains the test Pod and sensitive token path."
else
  echo "[FAIL] No matching sensitive token event for $POD appeared within 30 seconds."
  printf '%s\n' "$EVENT_LOGS"
  exit 1
fi

echo "[INFO] SIGKILL behavior for suspicious execs requires a separate image containing a matching executable; this scenario does not claim that test passed."
