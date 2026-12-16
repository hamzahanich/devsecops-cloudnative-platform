#!/usr/bin/env bash
set -euo pipefail

SENSOR_NS=kube-system
TEST_NS=suricata-test
BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MARKER="SURICATA-$(date +%s)-$RANDOM"

cleanup() {
  kubectl delete namespace "$TEST_NS" --wait=false >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "=== Suricata live HTTP detection test ==="
SENSOR_POD="$(kubectl get pod -n "$SENSOR_NS" -l app.kubernetes.io/name=suricata -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
if [ -z "$SENSOR_POD" ]; then
  echo "[FAIL] Suricata DaemonSet has no scheduled sensor pod."
  exit 1
fi
NODE="$(kubectl get pod -n "$SENSOR_NS" "$SENSOR_POD" -o jsonpath='{.spec.nodeName}')"
if [ -z "$NODE" ]; then
  echo "[FAIL] The selected Suricata pod is not scheduled."
  exit 1
fi
if ! kubectl exec -n "$SENSOR_NS" "$SENSOR_POD" -- test -d /sys/class/net/cni0; then
  echo "[FAIL] cni0 is missing in the selected node network namespace."
  exit 1
fi

# Start from an empty test namespace: Pod specs are immutable, so a leftover
# client pod would reject the new marker on re-apply.
kubectl delete namespace "$TEST_NS" --ignore-not-found --wait=true >/dev/null 2>&1 || true

if ! sed -e "s/SURICATA_TEST_NODE/$NODE/g" -e "s/SURICATA_TEST_MARKER/$MARKER/g" \
  "$BASE_DIR/suricata/test/workloads.yaml" | kubectl apply -f -; then
  echo "[FAIL] Could not create the same-node test workloads (check the Kyverno policies)."
  exit 1
fi
kubectl wait -n "$TEST_NS" --for=condition=Ready pod/suricata-http-server --timeout=120s

phase=""
for attempt in $(seq 1 60); do
  phase="$(kubectl get pod -n "$TEST_NS" suricata-http-client -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  if [ "$phase" = Succeeded ]; then
    break
  elif [ "$phase" = Failed ]; then
    kubectl logs -n "$TEST_NS" suricata-http-client || true
    echo "[FAIL] The HTTP marker request did not complete."
    exit 1
  fi
  sleep 2
done
if [ "$phase" != Succeeded ]; then
  kubectl describe pod -n "$TEST_NS" suricata-http-client || true
  echo "[FAIL] Timed out waiting for the HTTP marker request."
  exit 1
fi

echo "[INFO] HTTP marker request completed; waiting for EVE alert $MARKER."
for attempt in $(seq 1 30); do
  if kubectl exec -n "$SENSOR_NS" "$SENSOR_POD" -- sh -c \
    'grep -F "LAB Suricata HTTP marker detected" /var/log/suricata/eve.json 2>/dev/null | grep -F "'"$MARKER"'" | tail -n 1' \
    | grep -Eq '"signature_id"\s*:\s*1000001'; then
    echo "[PASS] Suricata wrote the custom-rule alert to EVE JSON (sid 1000001)."
    exit 0
  fi
  sleep 2
done

echo "[FAIL] No matching EVE JSON alert appeared. Check the sensor logs and cni0 capture."
kubectl logs -n "$SENSOR_NS" "$SENSOR_POD" --tail=80 || true
exit 1
