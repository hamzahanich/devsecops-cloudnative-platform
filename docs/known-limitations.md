# Known limitations

- Suricata is an IDS, not inline IPS. It records a matching alert but does not block packets.
- Suricata reads cni0 on each Linux node. The demo verifies same-node Pod traffic; host-network and all cross-node traffic are not claimed.
- Suricata needs host networking, NET_RAW and NET_ADMIN to capture packets. It is not run privileged; the rest of its capabilities are dropped.
- The included Suricata test has not been run against the user's K3s cluster from this environment.
- Tetragon rules are observational. The setuid detector records sys_setuid(0) attempts; it does not prove escalation succeeded. No process-killing action is configured.
- Kyverno policy and keyless-signature changes require live API admission tests. The signed-image positive path requires a public or otherwise Kyverno-readable GHCR package.
- GitHub Actions signing runs only on pushes to main with OIDC permission. Pull requests scan and upload an SBOM but do not publish or sign.
- A HIGH/CRITICAL Trivy finding can fail CI and prevent image publication/signing; update the image or document a justified exception before claiming a successful release.
- Kubernetes NetworkPolicy only has effect when the active CNI enforces it. No quarantine controller exists.
- Prometheus/Grafana are optional and provide metrics only. There are no custom security alert rules or a SIEM.
- The repository does not provide automatic eBPF policy validation on every supported kernel/CNI combination; runtime tests are environment-specific.
- This validation environment cannot start a local Kubernetes cluster: Kyverno, Tetragon and live Suricata tests are NOT VERIFIED.
- Local Trivy found 6 HIGH findings in Go 1.27.4; rebuild with Go 1.27.5 and rescan before publication.
- Local Cosign verification is blocked by Sigstore CDN DNS resolution; a historical GitHub Actions run did execute signing and verification successfully on main.
- GitHub-hosted Kind: Suricata generated HTTP 200 traffic but did not produce SID 1000001 in EVE JSON on the Kind `eth0` capture. Kind Pod traffic does not provide the same capture path as K3s `cni0`; rerun on K3s for final evidence.
- GitHub-hosted Kind: Tetragon deployed and applied four TracingPolicies, but the sensitive-file scenario produced no exporter event. This run needs a dedicated Linux runner with host kernel/BTF access or a real K3s node.