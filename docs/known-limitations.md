# Known limitations

- Suricata is an IDS, not inline IPS. It records a matching alert but does not block packets.
- Suricata reads cni0 on each Linux node. The demo verifies same-node Pod traffic; host-network and all cross-node traffic are not claimed.
- Suricata needs host networking, NET_RAW and NET_ADMIN to capture packets. It is not run privileged; the rest of its capabilities are dropped.
- The included Suricata test has not been run against the user's K3s cluster from this environment.
- Tetragon rules are observational. The setuid detector records sys_setuid(0) attempts; it does not prove escalation succeeded. No process-killing action is configured.
- Kyverno policy and keyless-signature changes require live API admission tests. The signed-image positive path requires a public or otherwise Kyverno-readable GHCR package. Offline CLI evaluation of the CEL expressions is not an admission test.
- GitHub Actions signing runs only on pushes to main with OIDC permission. Pull requests scan and upload an SBOM but do not publish or sign.
- A HIGH/CRITICAL Trivy finding can fail CI and prevent image publication/signing; update the image or document a justified exception before claiming a successful release.
- Kubernetes NetworkPolicy only has effect when the active CNI enforces it. No quarantine controller exists.
- Prometheus/Grafana are optional and provide metrics only. There are no custom security alert rules or a SIEM. ServiceMonitor resources stay disabled in the core install because they need the monitoring stack's CRDs; enable tetragon.prometheus.serviceMonitor or kyverno admissionController.serviceMonitor after installing it.
- The repository does not provide automatic eBPF policy validation on every supported kernel/CNI combination; runtime tests are environment-specific.
