# CV evidence matrix

The current CV was not present in the workspace during this audit. This matrix uses only the claims listed in the project mission; it is provisional and must be reconciled with the actual CV before making wording decisions.

| Claim listed in the mission | Source evidence | Verified status | Action |
|---|---|---|---|
| Tetragon privilege-escalation detection | `ebpf-tetragon/policies/01-detect-privilege-escalation.yaml` observes `sys_setuid(0)` attempts with a Post action | Source inspected; no cluster event captured | Say “configured to observe setuid-to-UID-0 attempts” until runtime test evidence exists |
| Suricata IDS traffic analysis | No Suricata file or configuration was found in the inspected repository search | Unsupported by this repository snapshot | Provide the CV and decide whether to implement a minimal demo or narrow the claim |
| Kyverno root restriction | `kyverno/policies/01-disallow-root-user.yaml`; scenario in `scenarios/02-test-kyverno-prevention.sh` | Policy and assertion exist; no live admission result captured | Run scenario against installed Kyverno and retain the denial |
| Blocking unsigned images | `kyverno/policies/06-verify-image-cosign.yaml`; `scenarios/03-test-supply-chain-verification.sh` | Policy and assertion exist; key and registry behavior not tested | Run signed and unsigned image checks against the configured key |
| Trivy scanning | `supply-chain/scan-trivy.sh` | Script exists; its first scan command ignores failures; no report captured | Remove or explain the non-gating command, run scan, retain JSON report |
| Syft SBOM generation | `supply-chain/generate-sbom.sh` | Script exists; no SBOM generated in this audit | Run against a built image and retain SPDX/CycloneDX outputs |
| Cosign signing | `supply-chain/sign-image.sh`, `supply-chain/keys/cosign.pub` | Script and public key exist; private key and signature verification not available here | Run with the matching private key and verify the image |
| CI/CD integration | `supply-chain/ci-pipeline.yaml` plus `.github/workflows/repository-validation.yml` | Static validation workflow added on this branch; run 7 passed shell, Python and YAML syntax checks after a trailing-whitespace fix; this does not build, scan or sign an image, and the image pipeline is not active | Avoid claiming automated supply-chain CI/CD until an image pipeline runs successfully |

## Required next input

Attach or paste the exact current CV. This matrix must be updated against its exact wording, including whether each statement is past-tense implementation, project work in progress, or planned work.
