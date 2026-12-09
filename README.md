# Cloud-Native DevSecOps Platform: Runtime Security, eBPF & Zero Trust

[![Kubernetes](https://img.shields.io/badge/Kubernetes-k3s-326CE5?logo=kubernetes&logoColor=white)](https://k3s.io/)
[![eBPF](https://img.shields.io/badge/eBPF-Cilium%20Tetragon-orange?logo=linux&logoColor=white)](https://tetragon.io/)
[![Kyverno](https://img.shields.io/badge/Policy%20Engine-Kyverno-blue)](https://kyverno.io/)
[![Cosign](https://img.shields.io/badge/Supply%20Chain-Cosign-red)](https://github.com/sigstore/cosign)
[![Trivy](https://img.shields.io/badge/Vulnerability%20Scan-Trivy-00A871)](https://trivy.dev/)
[![Monitoring](https://img.shields.io/badge/Observability-Prometheus%20%26%20Grafana-E6522C?logo=prometheus&logoColor=white)](https://prometheus.io/)
[![Security](https://img.shields.io/badge/Architecture-Zero%20Trust-success)](#)

---

## 📌 Executive Summary

Learning prototype for cloud-native security. The repository contains configuration and demo scripts; live behavior is not claimed until each scenario has been run on a cluster.

1. **Software supply chain**: scripts for Trivy scanning, Syft SBOM generation, and Cosign signing and verification. These scripts are not connected to an active image CI pipeline yet.
2. **Admission policy configuration (Kyverno)**: policies are configured for non-root workloads, read-only filesystems, dropped capabilities, pinned tags and image signature verification. Admission behavior still needs cluster tests.
3. **Runtime event configuration (Tetragon)**: tracing policies are configured to observe selected syscall and sensitive-file events. They do not currently claim SIGKILL enforcement.
4. **Quarantine prototype**: a Python controller can label Pods in `secured-apps`; NetworkPolicies define the intended restrictions. Event-to-label behavior and network enforcement still need testing.
5. **Monitoring configuration**: Prometheus rules and a Grafana dashboard are included, but target health and alert behavior are not verified.

---

## 🏛️ Architecture Overview

```text
Image
  -> Trivy scan / Syft SBOM / Cosign sign and verify scripts
  -> Kubernetes API
       -> Kyverno admission policies (configured, cluster behavior unverified)
       -> secured-apps Pods
            -> Tetragon tracing policies (configured observation)
                 -> Python controller (intended event consumer)
                      -> quarantine label in secured-apps
                           -> NetworkPolicy restrictions (CNI behavior unverified)
Prometheus and Grafana manifests provide a separate monitoring path.
```

---

## 📁 Repository Structure

```text
├── .github/workflows/repository-validation.yml # Shell, Python and YAML syntax checks
├── Makefile                                  # Standard automation targets (build, deploy, test)
├── cluster/                                  # Cluster bootstrap & hardened k3s config
│   ├── install-k3s.sh                        # Hardened k3s installer with eBPF mount checks
│   └── k3s-config.yaml                       # Hardened k3s server configuration
├── ebpf-tetragon/                            # Runtime kernel surveillance via eBPF
│   ├── values-tetragon.yaml                  # Helm values with Prometheus export enabled
│   └── policies/                             # eBPF TracingPolicy CRDs
│       ├── 01-detect-privilege-escalation.yaml  # Observes sys_setuid(0) attempts
│       ├── 02-sensitive-file-access.yaml        # Observes configured sensitive paths
│       ├── 03-suspicious-binary-exec.yaml       # Observes configured executable paths
│       └── 04-namespace-breakout.yaml           # Observes setns and mount syscalls
├── kyverno/                                  # Zero-Trust Admission Controller
│   ├── values-kyverno.yaml                   # Helm configuration for Kyverno
│   └── policies/                             # Declarative ClusterPolicies (Enforce)
│       ├── 01-disallow-root-user.yaml           # Enforces runAsNonRoot: true
│       ├── 02-readonly-root-filesystem.yaml     # Enforces readOnlyRootFilesystem: true
│       ├── 03-drop-all-capabilities.yaml        # Drops ALL Linux capabilities
│       ├── 04-disallow-privilege-escalation.yaml# Enforces allowPrivilegeEscalation: false
│       ├── 05-block-latest-tag.yaml             # Rejects untagged & :latest images
│       └── 06-verify-image-cosign.yaml          # Cryptographic signature verification
├── supply-chain/                             # Supply-chain scripts (not active CI)
│   ├── Dockerfile.demo                       # Multi-stage distroless hardened container
│   ├── generate-keys.sh                      # Cosign ECDSA keypair generation
│   ├── scan-trivy.sh                         # Static vulnerability & IaC scanner
│   ├── generate-sbom.sh                      # SPDX and CycloneDX SBOM generator (Syft)
│   ├── sign-image.sh                         # Container image signing & SBOM attestation
│   └── ci-pipeline.yaml                      # Pipeline draft; not discovered by GitHub Actions here
├── network-security/                         # Network security & dynamic isolation
│   ├── default-deny-all.yaml                 # Baseline Zero-Trust NetworkPolicy
│   ├── allow-dns-and-monitoring.yaml         # Whitelisted DNS & scraping egress
│   └── auto-quarantine/                      # Automated response controller
│       ├── quarantine-controller.py          # Intended event listener and labeler
│       ├── quarantine-deployment.yaml        # In-cluster deployment & RBAC
│       └── quarantine-networkpolicy.yaml     # Quarantine selector in secured-apps
├── monitoring/                               # Observability & Alerting
│   ├── prometheus/
│   │   ├── values-prometheus.yaml            # Prometheus stack configuration
│   │   └── alerts-devsecops.yaml             # Critical PrometheusRule definitions
│   └── grafana/
│       └── dashboards/
│           └── devsecops-dashboard.json      # Executive SOC Grafana dashboard
├── scenarios/                                # Controlled demo scenarios (cluster tests required)
│   ├── 01-test-tetragon-detection.sh         # Assert a Tetragon sensitive-file event
│   ├── 02-test-kyverno-prevention.sh         # Test admission policy rejection
│   ├── 03-test-supply-chain-verification.sh  # Test Cosign unsigned image rejection
│   └── 04-test-network-quarantine.sh         # Manual label and DNS before/after check
├── docs/                                     # Technical documentation
│   ├── architecture-technique.md             # In-depth architectural specification
│   ├── as-built-architecture.md              # Current source-backed design
│   ├── cv-evidence-matrix.md                 # CV claim-to-source mapping
│   ├── demo-runbook.md                       # Demo commands and evidence gates
│   ├── interview-preparation.md              # Explanations and likely questions
│   └── known-limitations.md                  # Unverified behavior and gaps
└── scripts/
    ├── bootstrap.sh                          # Automated one-click deployment
    └── status.sh                             # Full-stack diagnostic and audit script
```

---

## 🚀 Quick Start Guide

### 1. Prerequisites
- Linux machine or WSL2 (kernel 5.15+ with eBPF support enabled)
- `kubectl`, `helm` (v3+), `make`

### 2. Automated Bootstrap
Clone and deploy the platform:
```bash
git clone https://github.com/hamzahanich/devsecops-cloudnative-platform.git
cd devsecops-cloudnative-platform
make all
```

`make all` does not run the separate `supply-chain` target. Run the image build, scan, SBOM and signing steps independently.

### 3. Check Platform Health
```bash
make status
```

### 4. Run Demonstration Scenarios (Red Team vs Blue Team)
```bash
make test
```

Individual test executions:
```bash
# Scenario 1: observe a Tetragon event (SIGKILL is not tested)
./scenarios/01-test-tetragon-detection.sh

# Scenario 2: Zero-Trust Admission Rejection (Kyverno blocks root user and writable fs)
./scenarios/02-test-kyverno-prevention.sh

# Scenario 3: Supply Chain Validation (Kyverno rejects unsigned container image)
./scenarios/03-test-supply-chain-verification.sh

# Scenario 4: manually label a pod and check DNS before and after
./scenarios/04-test-network-quarantine.sh
```

### 5. Access Observability (Grafana)
```bash
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80
# Open http://localhost:3000 (admin / admin)
```

---

## Wazuh SIEM integration

The lab can connect an external Wazuh OVA to the Kali K3s node. The Wazuh agent collects Tetragon `export-stdout` container logs and `k3s.service` journald messages. Manager-side rules create alerts for the repository's four Tetragon policy names. This integration must be applied and verified with the [Wazuh runbook](wazuh/README.md) before claiming end-to-end event ingestion.

## 🛡️ Configured policies (runtime behavior unverified)

| Layer | Policy / Rule | Source behavior | Status |
| :--- | :--- | :--- | :---: |
| **Tetragon** | UID-zero setuid attempt | Emits a Post event for `sys_setuid(0)` | Needs runtime test |
| **Tetragon** | Sensitive file access | Emits configured file-open events | Needs runtime test |
| **Tetragon** | Selected executable paths | Emits Post events; no kill action | Needs runtime test |
| **Kyverno** | Pod hardening and signature checks | Enforce policies are present | Needs admission tests |
| **NetworkPolicy** | Quarantined Pod selector | Rules exist in `secured-apps`; normal allow selector excludes that label | Needs connectivity test |
| **Supply chain** | Trivy, Syft, Cosign | Local scripts exist; Trivy scan command currently ignores one scan exit code | Needs execution |
| **GitHub Actions** | Repository validation | Shell, Python and YAML syntax checks | Workflow run 22 passed shell, Python and YAML syntax checks at earlier commit `a0b8fceb`; final scenario-script edits need a rerun |

---

## 📜 License
This project is licensed under the [MIT License](LICENSE).
