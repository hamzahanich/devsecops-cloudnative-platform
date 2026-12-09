# As-built architecture

## Status

This describes source files on branch `recovery/48-hour-devsecops`, based on a read-only GitHub inspection. No cluster was available to prove that manifests are accepted or that runtime behavior works. The repository currently has configuration and demo scripts; a YAML file alone is not runtime evidence.

## Architecture

```text
Image source
  -> Trivy scan script (supply-chain/scan-trivy.sh)
  -> Syft SBOM script (supply-chain/generate-sbom.sh)
  -> Cosign sign and verify script (supply-chain/sign-image.sh)
  -> Kubernetes API
       -> Kyverno admission policies (kyverno/policies/)
       -> secured application Pods (namespace: secured-apps)
            -> Linux kernel events
                 -> Tetragon TracingPolicies and JSON export
                      -> Python quarantine controller
                           -> security-status=quarantined Pod label
                                -> NetworkPolicy selection
Prometheus/Grafana provide metrics. The Wazuh OVA is a separate SIEM: the Kali Wazuh agent is configured to collect Tetragon JSON export-stdout logs and filtered k3s.service journald messages; Wazuh manager rules create alerts for configured Tetragon policy names. This path is configured in the repository but remains subject to live validation.
```

The arrows after configuration are intended data flows. They have not been validated end to end in a live cluster.

## What the source configures

- Trivy scans an image and writes JSON; its vulnerability-gate command currently ends with `|| true`, so that command does not fail on findings.
- Syft produces SPDX and CycloneDX SBOM files under `supply-chain/reports/`.
- Cosign signs and verifies an image using a local private key. The private key is not included in the repository.
- Six Kyverno ClusterPolicies describe root, writable filesystem, capabilities, privilege escalation, image tags, and Cosign signature rules.
- Four Tetragon TracingPolicies observe sensitive-file access, UID-zero setuid attempts, selected executable paths, and setns/mount calls. In this branch, the policies use Post events; they do not claim kernel SIGKILL enforcement.
- The quarantine controller reads Tetragon export logs, applies a label only in `secured-apps`, and has namespace-scoped Roles for reading Tetragon logs and patching Pods.
- NetworkPolicies define a default deny, selected DNS/HTTP/monitoring exceptions, and quarantine selection in `secured-apps`. The normal allow policy excludes quarantined Pods.
- A GitHub Actions workflow validates shell, Python and YAML syntax. Its first run failed on trailing whitespace in an existing values file; after removing it, run 7 passed shell, Python and YAML syntax checks. It does not build, scan, publish or sign an image.

## Boundaries

Kyverno decides whether a Kubernetes object may be admitted. Tetragon observes configured kernel hooks. The controller converts selected events into a Pod label. NetworkPolicy enforcement depends on the cluster network policy implementation. Prometheus and Grafana are intended for metrics and dashboards, not a complete SIEM.

## Evidence still required

Run the independent demos in [demo-runbook.md](demo-runbook.md) on the intended K3s host. Save command output and cluster version with the result. Do not describe any end-to-end path as working until those observations exist.
