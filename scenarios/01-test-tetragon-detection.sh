#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="test-runtime-security"
POD="attacker-pod"
SENSITIVE_TOKEN="/var/run/secrets/kubernetes.io/serviceaccount/token"
EVENT_FILE="$(mktemp)"

cleanup() {
  if [[ -n "${STREAM_PID:-}" ]]; then
    kill "$STREAM_PID" 2>/dev/null || true
    wait "$STREAM_PID" 2>/dev/null || true
  fi
  rm -f "$EVENT_FILE"
  kubectl delete namespace "$NAMESPACE" --wait=false >/dev/null 2>&1 || true
}
trap cleanup EXIT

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

echo "--- Test 1A: Observe a sensitive-file event ---"
# /etc/shadow is denied to this non-root Pod before security_file_open runs.
# Read the temporary Pod's projected token without printing its contents.
kubectl exec -n "$NAMESPACE" "$POD" -- test -r "$SENSITIVE_TOKEN"
kubectl exec -n kube-system ds/tetragon -c tetragon -- tetra getevents -o compact --pods "$POD" >"$EVENT_FILE" 2>&1 &
STREAM_PID=$!
sleep 2
START_TIME="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
kubectl exec -n "$NAMESPACE" "$POD" -- cat "$SENSITIVE_TOKEN" >/dev/null 2>&1 || true

FOUND_STREAM_EVENT=false
for _ in $(seq 1 15); do
  if grep -Fq "$POD" "$EVENT_FILE" && grep -Fq "security_file_open" "$EVENT_FILE"; then
    FOUND_STREAM_EVENT=true
    break
  fi
  sleep 2
done

if [ "$FOUND_STREAM_EVENT" != true ]; then
  echo "[FAIL] Tetragon's live event stream did not show security_file_open for $POD."
  tail -20 "$EVENT_FILE"
  exit 1
fi
echo "[PASS] Tetragon's live event stream showed security_file_open for $POD."

EXPORT_LOGS="$(kubectl logs -n kube-system -l app.kubernetes.io/name=tetragon -c export-stdout --timestamps --since-time="$START_TIME" 2>&1 || true)"
if [[ "$EXPORT_LOGS" == *"$POD"* && "$EXPORT_LOGS" == *"$SENSITIVE_TOKEN"* ]]; then
  echo "[PASS] Tetragon's JSON exporter included the sensitive path for Wazuh."
else
  echo "[FAIL] Tetragon saw the event, but its JSON exporter did not show the Pod and path."
  printf '%s\n' "$EXPORT_LOGS" | tail -20
  exit 1
fi

echo "[INFO] SIGKILL behavior for suspicious execs requires a separate image containing a matching executable; this scenario does not claim that test passed."
