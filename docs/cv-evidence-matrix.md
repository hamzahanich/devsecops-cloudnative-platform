# CV evidence matrix

| CV claim | Repository evidence | Current status | Accurate wording |
|---|---|---|---|
| Tetragon detects privilege escalation attempts | eBPF policy observes sys_setuid(0); scenario/01 tests sensitive-file event | Policy is observational; test output previously passed on main, but current branch needs rerun | “Tetragon eBPF policies observe selected runtime events, including setuid-to-UID-0 attempts.” |
| Suricata analyzes Kubernetes traffic | AF_PACKET DaemonSet captures cni0, EVE JSON and custom URI rule with live test script | Implemented; live alert NOT VERIFIED on this branch | Say IDS on same-node Flannel Pod traffic only, after alert test passes |
| Kyverno blocks root containers and unsafe settings | Five ValidatingPolicies cover Pods and Deployment templates; scenario/02 | Implemented; current branch runtime NOT VERIFIED | “Kyverno enforces container hardening at admission” after test passes |
| Kyverno blocks unsigned images | ImageValidatingPolicy trusts exact main workflow identity; scenario/03 checks unsigned and optional signed image | Implemented; current branch runtime NOT VERIFIED | Claim signature enforcement only after unsigned-deny and signed-allow tests pass |
| Trivy/Syft/Cosign in CI | .github/workflows/supply-chain.yml builds, scans, creates SPDX artifact, keylessly signs/verifies on main | Workflow added; run outcome pending | “GitHub Actions runs Trivy and Syft and keylessly signs main-branch images with Cosign.” |

Do not describe Tetragon as killing processes, Suricata as inline IPS, or NetworkPolicy as automated quarantine.