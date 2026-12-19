#!/usr/bin/env bash
set -euo pipefail

SENSOR_NS=kube-system
TEST_NS=suricata-test
NODE_LABEL=security-demo
BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SENSOR_POD="$(kubectl get pod -n "$SENSOR_NS" -l app.kubernetes.io/name=suricata -o jsonpath='{.items[0].metadata.name}')"
NODE=""
if [ -n "$SENSOR_POD" ]; then
  NODE="$(kubectl get pod -n "$SENSOR_NS" "$SENSOR_POD" -o jsonpath='{.spec.nodeName}')"
fi
LABEL_ADDED=0

cleanup() {
  kubectl delete namespace "$TEST_NS" --wait=false >/dev/null 2>&1 || true
  if [ "$LABEL_ADDED" = 1 ]; then
    kubectl label node "$NODE" "$NODE_LABEL-" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

if [ -z "$SENSOR_POD" ] || [ -z "$NODE" ]; then
  echo "[FAIL] Suricata DaemonSet has no scheduled sensor pod."
  exit 1
fi
CAPTURE_INTERFACE="${SURICATA_CAPTURE_INTERFACE:-cni0}"
if ! kubectl exec -n "$SENSOR_NS" "$SENSOR_POD" -- test -d "/sys/class/net/$CAPTURE_INTERFACE"; then
  echo "[FAIL] $CAPTURE_INTERFACE is missing in the selected node network namespace."
  exit 1
fi

kubectl label node "$NODE" "$NODE_LABEL=suricata" --overwrite >/dev/null
LABEL_ADDED=1
kubectl apply -f "$BASE_DIR/suricata/test/workloads.yaml"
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

echo "[INFO] HTTP marker request completed; waiting for EVE alert."
for attempt in $(seq 1 30); do
  if kubectl exec -n "$SENSOR_NS" "$SENSOR_POD" -- sh -c \
    'grep -E "\"signature_id\":[[:space:]]*1000001" /var/log/suricata/eve.json | grep -F "LAB Suricata HTTP marker detected" >/dev/null'; then
    echo "[PASS] Suricata wrote the custom-rule alert to EVE JSON (sid 1000001)."
    exit 0
  fi
  sleep 2
done

echo "[FAIL] No matching EVE JSON alert appeared. Check the sensor logs and cni0 capture."
kubectl logs -n "$SENSOR_NS" "$SENSOR_POD" --tail=80 || true
exit 1
