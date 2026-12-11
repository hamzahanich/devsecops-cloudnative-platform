# Verification report

Status is for this branch after edits. Static code was inspected, but no connected K3s cluster or Docker daemon is available in this authoring environment. Runtime status is therefore NOT VERIFIED unless the user reruns the named script on the target cluster.

| Component | Implemented | Static validation | Runtime verified | Limitations |
|---|---|---|---|---|
| Kyverno | Yes: hardening and keyless signature policies cover Pods and Deployment templates | Policy YAML and CEL need CI/Kyverno CLI validation | NOT VERIFIED on this branch | Signed-image positive path requires published GHCR image and live admission |
| Tetragon | Yes: four observational TracingPolicies retained | YAML/source review only | Prior main-branch sensitive-file scenario passed in user output; current branch NOT VERIFIED | Kernel, hook and exporter behavior vary by node |
| Suricata | Yes: pinned 8.0.8 IDS DaemonSet, cni0 AF_PACKET, EVE JSON and SID 1000001 rule | validate-config.sh is added; must run with Docker | NOT VERIFIED: no K3s cluster/Docker daemon here | Scope is same-node Pod traffic on cni0; not all cluster traffic |
| Trivy | Yes: local script and CI image scan | Shell/workflow source review only | NOT VERIFIED here | HIGH/CRITICAL findings fail the job |
| Syft | Yes: SPDX and CycloneDX local reports; SPDX CI artifact | Shell/workflow source review only | NOT VERIFIED here | CI artifact retention follows GitHub Actions settings |
| Cosign | Yes: keyless sign and verify on main pushes; Kyverno trusts exact workflow identity | Workflow/policy source review only | NOT VERIFIED here | No push/sign on pull requests; GHCR package must be reachable to Kyverno |

## Commands to obtain actual evidence

    make all
    ./scenarios/02-test-kyverno-prevention.sh
    ./scenarios/03-test-supply-chain-verification.sh
    ./scenarios/01-test-tetragon-detection.sh
    ./suricata/validate-config.sh
    ./suricata/test-suricata-detection.sh

Replace NOT VERIFIED only after the relevant command or workflow produces its actual output.