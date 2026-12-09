#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="monitoring"
POD="tetragon-policy-test"
POLICY="detect-sensitive-file-access"

cleanup() {
  kubectl delete pod "$POD" -n "$NAMESPACE" --wait=false >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "=== [Scenario 1] Tetragon Runtime Event Test ==="
# monitoring is exempt from the project's Kyverno root-user validation policy,
# and Tetragon's default JSON denylist does not suppress this namespace.
# This short-lived, unprivileged-root test Pod has no host mounts; it only opens
# its own /etc/shadow so the security_file_open policy can observe the hook.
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

echo "--- Test 1A: Observe the sensitive-file policy event ---"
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

echo "[INFO] SIGKILL behavior for suspicious execs requires a separate image containing a matching executable; this scenario does not claim that test passed."
