# CV evidence matrix

The current French and English PFE CV sources were inspected in the user's CV folder. This matrix follows their exact Kubernetes project claims and the related skills list.

| CV claim | Repository evidence | Verified status | CV action |
|---|---|---|---|
| Real-time privilege-escalation detection with Tetragon | `ebpf-tetragon/policies/01-detect-privilege-escalation.yaml` records a `sys_setuid(0)` attempt | Static workflow validates syntax; no Tetragon event captured on K3s. The policy covers this attempt path, not every privilege-change path or successful elevation. | Say “TracingPolicy configured to observe setuid-to-UID-0 attempts” until a live event is captured. |
| Suricata IDS analysis of cluster traffic | No Suricata configuration, deployment, rule or test was found in the repository. | Unsupported by this project snapshot. | Remove Suricata from the project stack and project bullet. Keep it in general skills only if backed by a separate lab/demo. |
| Kyverno blocks root containers | `kyverno/policies/01-disallow-root-user.yaml`; assertion in `scenarios/02-test-kyverno-prevention.sh` | Policy and fail-closed test source exist; no cluster admission output captured. | Describe as policy configuration until the denial is recorded. |
| Kyverno blocks unsigned images | `kyverno/policies/06-verify-image-cosign.yaml`; assertion in `scenarios/03-test-supply-chain-verification.sh` | Static key is present and matches committed public key; real image admission not tested. A newly generated key can differ from the policy key. | Avoid “blocks” as a proven result until a real signed/unsigned pair is tested with the policy key. |
| Trivy vulnerability scanning | `supply-chain/scan-trivy.sh` now writes JSON and returns nonzero for HIGH/CRITICAL findings | Workflow checks syntax only; no image scan/report was run. | Describe as a scanner script and threshold, not a completed scan result. |
| Syft SBOM | `supply-chain/generate-sbom.sh` creates SPDX and CycloneDX outputs | No SBOM artifact generated in this audit. | Describe as configured/scripted until artifacts are produced and retained. |
| Cosign image signing | `supply-chain/sign-image.sh` and `supply-chain/keys/cosign.pub` | No signature or attestation was created or verified in this audit. | Describe as signing/verification scripts, not a verified image. |
| Trivy, Syft and Cosign “in CI” | `supply-chain/ci-pipeline.yaml` is outside the GitHub Actions workflow directory. `.github/workflows/repository-validation.yml` only checks shell/Python/YAML syntax. | Run 22 passed syntax checks on earlier commit `a0b8fceb`; final scenario-script edits postdate that run. Image build, scan, SBOM, push and signature are not run by CI. | Replace “dans la CI / in CI” with “scripts de scan, SBOM et signature; workflow GitHub Actions de validation statique.” |
| Suricata in the general skills list | No evidence in this repository. | Outside this project. | Keep only if there is separate hands-on evidence; otherwise remove or qualify as lab familiarity. |
| Wazuh in the SIEM/EDR skills list (“labs, SC-200 preparation”) | No Wazuh deployment, agent, rule, dashboard or test in this repository. | Wazuh is already qualified as lab/preparation experience in the CV, but is not integrated into this project. | Keep the lab qualifier if accurate. Do not add it to the project stack or claim project integration yet. |

## Suggested project wording

**French**

> Configuration de politiques Kyverno pour le durcissement des Pods et la vérification de signatures, ainsi que de TracingPolicies Tetragon pour observer des tentatives ciblées (UID 0, accès à des fichiers sensibles, exécution de binaires). Scripts Trivy (seuil HIGH/CRITICAL), Syft (SPDX/CycloneDX) et Cosign; workflow GitHub Actions de validation statique.

This wording describes repository artifacts, not demonstrated runtime outcomes. After successful cluster tests, replace “configuration de” and “scripts” with outcome statements tied to captured evidence.

**English**

> Configured Kyverno policies for Pod hardening and signature verification, and Tetragon TracingPolicies to observe selected events (UID-0 attempts, sensitive-file access and selected executable paths). Added Trivy (HIGH/CRITICAL threshold), Syft (SPDX/CycloneDX) and Cosign scripts, plus a GitHub Actions static-validation workflow.

## Wazuh decision

Wazuh is already present in the CV's lab-level skills section. Adding it to this project would require a real deployment and a tested data path, such as forwarding selected Tetragon events to a Wazuh manager and demonstrating a correlated alert. That integration is outside the repairs verified here; keep it separate until demonstrated.
