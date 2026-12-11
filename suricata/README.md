# Suricata IDS

Suricata runs as a host-network DaemonSet on Linux K3s nodes. It uses AF_PACKET to read the node's Flannel bridge interface, cni0, in IDS mode. It writes alert and HTTP events as EVE JSON to /var/log/suricata/eve.json on each node.

## What this sensor sees

The default K3s networking setup uses Flannel. This project captures traffic on cni0 and the demo pins both test Pods to the node hosting the sensor. That makes same-node pod-to-pod HTTP traffic visible on the bridge.

This is a focused lab sensor, not full cluster coverage. It does not claim to see host-network traffic or all cross-node traffic; Flannel VXLAN traffic between nodes uses the overlay/underlay path and needs additional capture points. If your cluster uses a different CNI or Pod CIDR, update the interface and HOME_NET in config/suricata.yaml, then validate and reapply.

## Permissions

The container is not privileged. It adds NET_RAW to open packet sockets and NET_ADMIN for interface capture setup. It drops all other Linux capabilities. Host networking lets Suricata inspect the node interface; a hostPath volume exposes EVE logs. These permissions are limited to the sensor Pod.

The image is the maintained community image ghcr.io/jasonish/suricata:8.0.8, pinned to a release tag. The official Suricata project publishes software releases; its container image is community maintained.

## Install and inspect

From the repository root:

    ./suricata/install-suricata.sh
    kubectl get pods -n kube-system -l app.kubernetes.io/name=suricata -o wide

Inspect the newest EVE alerts:

    kubectl exec -n kube-system deploy/suricata -- tail -n 20 /var/log/suricata/eve.json

Because this is a DaemonSet, select a sensor Pod rather than a Deployment when running that command:

    SENSOR=$(kubectl get pod -n kube-system -l app.kubernetes.io/name=suricata -o jsonpath='{.items[0].metadata.name}')
    kubectl exec -n kube-system "$SENSOR" -- tail -n 20 /var/log/suricata/eve.json

Validate the config and custom rule with the pinned image:

    ./suricata/validate-config.sh

## Reproduce the IDS alert

The test briefly labels the sensor's node, schedules a compliant HTTP server and client on that same node, sends one request to /suricata-test?marker=lab, checks EVE for signature ID 1000001 and the expected message, then removes the test namespace and temporary node label.

    ./suricata/test-suricata-detection.sh

Expected evidence is a JSON object where event_type is alert, alert.signature_id is 1000001, and alert.signature is LAB Suricata HTTP marker detected. The script fails if that EVE record does not appear.

This live cluster test has not been run in this authoring environment. A PASS should be claimed only after running the script and seeing its output.

## Files

- config/suricata.yaml: AF_PACKET interface and EVE JSON output.
- rules/local.rules: harmless HTTP URI marker rule.
- k8s/: DaemonSet and generated ConfigMap.
- test/: two restricted, same-node HTTP Pods.
- install-suricata.sh: deploys the sensor.
- validate-config.sh: validates configuration and rule syntax.
- test-suricata-detection.sh: verifies a live alert.
