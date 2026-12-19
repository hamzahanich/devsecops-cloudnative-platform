# Sécurisation et détection d’intrusions sur un cluster Kubernetes

Projet personnel 2026 — `hamzahanich/devsecops-cloudnative-platform`

A small Blue Team learning project on K3s. It demonstrates admission prevention, runtime event detection, network IDS, and image supply-chain checks. Treat configured controls as implemented; treat live results as verified only after running their test scripts on your cluster.

## Architecture

~~~mermaid
flowchart LR
  subgraph Supply chain
    src[Demo source] --> trivy[Trivy scan]
    src --> syft[Syft SBOM]
    src --> cosign[Cosign keyless sign in GitHub Actions]
  end
  cosign --> ghcr[GHCR image]
  ghcr --> api[Kubernetes API]
  api --> kyverno[Kyverno admission policies]
  kyverno --> pods[Workload Pods]
  pods --> tetragon[Tetragon: kernel and process events]
  pods --> network[Flannel cni0 traffic]
  network --> suricata[Suricata IDS: AF_PACKET]
  suricata --> eve[EVE JSON alerts]
~~~

Tetragon and Suricata are independent sensors: Tetragon observes kernel/process behavior; Suricata inspects packets on the node interface described below. There is no event forwarding between them.

## Components

- **Kyverno** checks Pod requests and Deployment templates for non-root execution, read-only root filesystems, dropping all capabilities, disabled privilege escalation, non-latest image tags, and trusted Cosign signatures. The signature rule applies to images in secured-apps and production.
- **Tetragon** uses eBPF tracing policies to observe UID-zero setuid attempts, sensitive file opens, selected executable paths, and setns/mount activity. The policies observe; they do not kill processes.
- **Suricata** runs as a host-network DaemonSet in IDS mode, reads cni0 with AF_PACKET, and writes EVE JSON alerts on each node.
- **Supply chain** uses Trivy for image vulnerabilities, Syft for SPDX SBOMs, and Cosign keyless signing in GitHub Actions on main pushes.
- **NetworkPolicy** denies ingress and egress in secured-apps by default, with explicit DNS and monitoring allowances. There is no automated quarantine controller.
- **Prometheus/Grafana** are optional metrics only; they are not required for the security demo.

## Prerequisites

- A Linux K3s node using the default Flannel CNI for the Suricata cni0 test.
- Cluster-admin kubeconfig, kubectl, Helm 3, Bash, make, and outbound access to pull charts and images.
- For local supply-chain runs: Docker, Trivy, and Syft. GitHub Actions installs the build/signing tools itself.
- eBPF-capable Linux kernel and required mounts for Tetragon.

## Install

From the repository root:

    ./scripts/bootstrap.sh

This installs K3s if needed, Tetragon, Kyverno, the secured-apps NetworkPolicies, and Suricata. It does not install optional monitoring or generate signing keys.

Check status:

    ./scripts/status.sh

## Test the controls

### Kyverno

Run the Pod and Deployment admission tests:

    ./scenarios/02-test-kyverno-prevention.sh

The script expects Kyverno to deny root containers, writable root filesystems, missing drop: ALL, privilege escalation, and latest tags. It also checks that compliant Pod and Deployment requests are admitted.

Test image signatures:

    ./scenarios/03-test-supply-chain-verification.sh

This proves an unsigned project image is denied. To exercise the positive path after a successful main-branch workflow, set SIGNED_IMAGE to its published SHA tag:

    SIGNED_IMAGE=ghcr.io/hamzahanich/devsecops-cloudnative-platform/secured-app:<commit-sha> ./scenarios/03-test-supply-chain-verification.sh

### Tetragon

    ./scenarios/01-test-tetragon-detection.sh

The test opens the test Pod's own /etc/shadow and looks for the sensitive-file policy name and Pod name in Tetragon's event export. It does not prove privilege escalation succeeded and does not test SIGKILL.

### Suricata

Install and validate the sensor:

    ./suricata/install-suricata.sh
    ./suricata/validate-config.sh

Generate a same-node HTTP request and verify the EVE JSON alert:

    ./suricata/test-suricata-detection.sh

The script checks for SID 1000001 and the custom alert message. Read the EVE file from the selected sensor Pod:

    SENSOR=$(kubectl get pod -n kube-system -l app.kubernetes.io/name=suricata -o jsonpath='{.items[0].metadata.name}')
    kubectl exec -n kube-system "$SENSOR" -- tail -n 20 /var/log/suricata/eve.json

### Supply chain

Local build, scan and SPDX/CycloneDX generation:

    make supply-chain

GitHub Actions also builds and scans pull requests. On pushes to main it pushes the SHA-tagged GHCR image, generates an SPDX SBOM artifact, keylessly signs the image using GitHub OIDC, then verifies that signature against the exact workflow identity. No signing private key or secret is stored in the repository.

## Network capture scope

K3s defaults to Flannel; on this project sensor the selected capture interface is cni0. The alert test pins its client and server Pods to the sensor's node, so same-node Pod-to-Pod HTTP traffic crosses the bridge. This does not cover every cluster packet: host-network traffic and all cross-node VXLAN/underlay traffic are outside this sensor's stated coverage. If your CNI or Pod CIDR differs, change the interface and HOME_NET settings in suricata/config/suricata.yaml and revalidate.

Suricata uses hostNetwork and only NET_ADMIN and NET_RAW capabilities, with all other capabilities dropped. It is not privileged. Host networking exposes the node interface; NET_RAW permits packet sockets and NET_ADMIN permits capture setup. EVE JSON is persisted under /var/log/suricata on each node.

## Known limitations

- Runtime tests require a reachable K3s cluster and have not been run by this source-editing environment.
- Suricata coverage is limited to cni0 on each node; the included alert test deliberately covers same-node Pod traffic only.
- Tetragon's four policies are observational. The UID-zero rule detects a specific setuid(0) attempt, not every privilege-change path.
- The Kyverno signature rule trusts one exact main-branch GitHub Actions identity and validates images only in secured-apps and production. The positive signed-image admission test needs a published GHCR package accessible to Kyverno.
- Trivy may fail the pipeline on fixed or unfixed HIGH/CRITICAL findings according to the configured filter. A failed scan stops the job before signing.
- Default-deny NetworkPolicies are enforced only if the active CNI implements Kubernetes NetworkPolicy.
- Prometheus/Grafana are optional metrics tooling; no security alert dashboard is claimed.

## Evidence

See docs/verification-report.md for the implementation and validation status. Do not report a runtime PASS until the matching script prints PASS on the target cluster.