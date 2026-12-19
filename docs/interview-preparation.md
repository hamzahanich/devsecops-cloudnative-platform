# Interview preparation

## Two-minute explanation

“I built a small Kubernetes security lab on K3s with controls at build, admission, runtime and network layers. GitHub Actions builds a demo image, Trivy checks known vulnerabilities, Syft produces an SPDX inventory, and Cosign signs the main-branch image using GitHub OIDC. Kyverno verifies that signature in selected namespaces and also checks that Pods and Deployment templates run non-root, use a read-only root filesystem, drop all capabilities, disable privilege escalation and avoid the latest tag.

“At runtime, Tetragon uses eBPF to observe selected kernel events such as sensitive-file access and a setuid-to-zero attempt. Separately, Suricata runs in IDS mode on the K3s Flannel cni0 bridge, writes EVE JSON, and has a harmless HTTP URI rule that the demo test triggers. The capture test pins both Pods to one node, so I only claim same-node Pod traffic visibility. The two sensors do not forward events to each other. NetworkPolicy provides static default-deny in secured-apps; there is no automatic quarantine. I distinguish configured components from tests I have actually run.”

## Explain the tools

- **Kyverno:** evaluates create/update requests before Kubernetes stores objects; here it checks Pod security fields, Deployment templates, and image signatures.
- **Tetragon:** hooks selected kernel activity with eBPF and emits events. The included actions observe activity; they do not kill processes.
- **Suricata:** inspects packets on an explicitly selected interface. An IDS alert is telemetry, not packet blocking.
- **Trivy, Syft, Cosign:** scan known vulnerabilities, inventory packages, and verify signer identity. A signature proves who signed an image digest, not that the image is safe.

## Likely questions

**Does Tetragon prove privilege escalation succeeded?** No. This tracing policy observes a sys_setuid(0) attempt. It does not cover every credential-changing path or prove the kernel accepted the change.

**Does Suricata see all Kubernetes traffic?** No. This demo captures cni0 on each node and tests same-node Pod traffic. Host-network traffic and all cross-node VXLAN/underlay flows need other capture points.

**Does Suricata block the HTTP request?** No. It is in IDS mode and writes an EVE JSON alert.

**How does Kyverno know which signer to trust?** It checks the Cosign keyless certificate identity and OIDC issuer for the exact main-branch workflow path.

**What happens if Trivy finds a critical issue?** The CI job fails before the image is published or signed.

**Why retain NetworkPolicy?** It is a simple static deny-by-default control for secured-apps, assuming the CNI enforces NetworkPolicy. It is not an automated response.

**What is not verified?** Any behavior that requires the target cluster or a successful CI execution is labeled NOT VERIFIED in docs/verification-report.md.

**Que peut-on montrer sans inventer de résultat ?** Montrer le build Docker réussi, la validation Suricata réussie, les 9 packages Syft, les chiffres Trivy locaux et les runs GitHub Actions historiques. Distinguer clairement chaque test live encore NON VÉRIFIÉ.

**Résultats live GitHub Actions vérifiés :** Kyverno a réalisé 9 tests passants sur Kind; Supply Chain a passé Trivy, produit 9 packages Syft et signé/vérifié l’image avec Cosign OIDC. Suricata a généré HTTP 200 sur Kind mais n'a pas écrit l'alerte SID 1000001 sur `eth0`; Tetragon s'est déployé mais n'a exporté aucun événement sensible sur ce runner.