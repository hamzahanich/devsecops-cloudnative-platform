# Demo runbook

Run these from the repository root on the target K3s node. Record the branch/commit and preserve actual output; do not use a script's expected text as proof.

## Environment check

    git rev-parse HEAD
    kubectl get nodes -o wide
    kubectl get pods -A

## Deploy core

    ./scripts/bootstrap.sh
    ./scripts/status.sh

## Kyverno prevention and image verification

    ./scenarios/02-test-kyverno-prevention.sh
    ./scenarios/03-test-supply-chain-verification.sh

After the main workflow publishes a signed image, test the positive signature path:

    SIGNED_IMAGE=ghcr.io/hamzahanich/devsecops-cloudnative-platform/secured-app:<commit-sha> ./scenarios/03-test-supply-chain-verification.sh

## Tetragon

    ./scenarios/01-test-tetragon-detection.sh

Capture the script output and Tetragon Pod logs if it fails. The policy test observes an attempt to open its own /etc/shadow; it does not test SIGKILL.

## Suricata

    ./suricata/validate-config.sh
    ./suricata/test-suricata-detection.sh

Expected PASS must come from a matching EVE JSON event with SID 1000001 and the message LAB Suricata HTTP marker detected. Inspect the sensor file:

    SENSOR=$(kubectl get pod -n kube-system -l app.kubernetes.io/name=suricata -o jsonpath='{.items[0].metadata.name}')
    kubectl exec -n kube-system "$SENSOR" -- tail -n 30 /var/log/suricata/eve.json

## Supply chain

    make supply-chain IMAGE=secured-app:demo

GitHub Actions is the signing path. A push to main builds, scans, uploads the SPDX SBOM, pushes the image and performs keyless Cosign sign/verify. Pull requests do not publish or sign.

## Optional metrics

    make monitoring
    kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

Prometheus/Grafana are optional and contain no project-specific security alert rules.