# Architecture and event flow

## Build and admission

1. GitHub Actions builds the demo image on pull requests and pushes to main.
2. Trivy checks the image for HIGH and CRITICAL vulnerabilities. Syft creates an SPDX SBOM artifact.
3. A main-branch workflow push publishes the image to GHCR and uses GitHub OIDC for Cosign keyless signing. The workflow immediately verifies the signature against its own identity.
4. Kubernetes sends Pod and Deployment create/update requests to Kyverno. Kyverno evaluates hardening fields and, for secured-apps/production images, verifies the Cosign signature.
5. Accepted workloads are scheduled. A Deployment template is checked directly and its generated Pods are checked again when admitted.

## Runtime detection

1. A process runs inside a Linux container.
2. Tetragon's eBPF programs observe selected kernel hooks and syscalls.
3. The configured tracing policies emit structured events to Tetragon's exporter. No policy in this project sends SIGKILL.

## Network detection

1. Same-node Pod-to-Pod traffic traverses the K3s Flannel cni0 bridge.
2. Suricata's host-network DaemonSet reads cni0 with AF_PACKET in IDS mode.
3. A custom HTTP URI rule raises alert SID 1000001.
4. Suricata writes the alert to EVE JSON at /var/log/suricata/eve.json on the node.

Tetragon and Suricata are separate sensors. No integration or automated response connects them.

## Capture and trust boundaries

- Suricata observes the configured cni0 interface, not all traffic in the cluster. The test pins both Pods to the sensor node.
- The Suricata container is not privileged. It adds NET_RAW and NET_ADMIN; all other capabilities are dropped. A hostPath directory holds EVE logs.
- Tetragon requires node-level eBPF access. It uses the chart's default capability set (SYS_ADMIN, SYS_PTRACE, SYS_RESOURCE, DAC_OVERRIDE, SYSLOG) instead of a privileged container; set tetragon.securityContext.privileged: true in ebpf-tetragon/values-tetragon.yaml if your node needs it.
- Kyverno excludes kube-system, kyverno, monitoring, and the dedicated tetragon-test namespace from the general container-hardening policies. Keep workload namespaces out of this list.
- Image signatures are trusted only from the exact main branch workflow and only enforced in secured-apps and production.
