# As-built architecture

This document describes repository configuration at the time of writing. Static presence is not proof of successful runtime behavior.

| Area | What is configured | Evidence gate |
|---|---|---|
| Admission | Kyverno ValidatingPolicies for Pods and Deployment templates; an ImageValidatingPolicy trusts a GitHub Actions Cosign identity | Run scenarios/02 and 03 against the live cluster; run signed-image positive case with SIGNED_IMAGE |
| Runtime | Four Tetragon TracingPolicies use observational actions | Run scenarios/01 and inspect exported event |
| Network IDS | Suricata 8.0.8 DaemonSet on cni0, AF_PACKET IDS capture, EVE JSON, custom HTTP rule | Run suricata/validate-config.sh and suricata/test-suricata-detection.sh |
| Supply chain | Trivy and Syft scripts plus a GitHub Actions build/scan/SBOM/keyless Cosign workflow | Run CI; confirm SHA-tagged GHCR package and signature |
| Network isolation | Default-deny and explicit allow NetworkPolicies in secured-apps | Verify with a CNI that enforces NetworkPolicy |
| Observability | Optional standard Prometheus/Grafana metrics stack only | Metrics endpoint and scrape state need environment checks |

## Current scope

No Wazuh integration, event forwarder, quarantine controller, or security alert dashboard is part of the design. Tetragon and Suricata operate independently. NetworkPolicy is static and does not automatically respond to detection.

## Verification status

The earlier main branch had passing user-reported tests for the Tetragon sensitive-file event, Kyverno rejection of an unsigned image, and a manual NetworkPolicy DNS check. This branch changes Kyverno policy resource matching and signature trust and introduces Suricata. Those new runtime behaviors must be re-tested; previous output does not verify this branch.