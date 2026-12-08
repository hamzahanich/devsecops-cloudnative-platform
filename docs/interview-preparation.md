# Interview preparation

## Two-to-three-minute project explanation

“I built a cloud-native security project on K3s to demonstrate controls at several points in a container's life. Before deployment, Trivy scans images for known vulnerabilities, Syft inventories packages into an SBOM, and Cosign can sign and verify an image. Those tools answer different questions: vulnerabilities, contents, and signer integrity.

At admission time, Kyverno policies are configured to reject unsafe Pods and unsigned images. At runtime, Tetragon tracing policies observe selected kernel events such as sensitive-file access and attempts to set the UID to zero. A Python controller reads Tetragon's JSON export and labels suspicious Pods in the secured-apps namespace. A NetworkPolicy is intended to restrict the labeled Pod; its scope and allow rules must be checked because Kubernetes combines NetworkPolicy allows.

The repository also contains Prometheus and Grafana configuration. I separate what is configured from what has been demonstrated: the policies and scripts are source evidence, while admission denials, runtime events, signature verification, network isolation and alert firing need captured cluster results. I found and corrected a pointer-versus-UID filter, tightened the controller's RBAC and namespace scope, and fixed tests that could print PASS without evidence. The remaining work is to run each demo on the target cluster and align the final claims with my exact CV.”

## Explain the components simply

### Trivy, Syft and Cosign

- **What:** image scanner, package inventory generator, and image signer/verifier.
- **Why:** they answer different supply-chain questions.
- **Example:** Trivy can report a vulnerable package; Syft lists that package in the image; Cosign can verify a trusted key signed the image.
- **Limit:** a signature proves who signed a digest, not that the contents are safe.
- **Repository:** `supply-chain/scan-trivy.sh`, `generate-sbom.sh`, `sign-image.sh`.
- **Interview version:** “I use separate tools for vulnerability findings, component inventory and artifact integrity.”

### Kyverno

- **What:** Kubernetes admission policy engine.
- **Why:** it evaluates an API request before the object is stored and scheduled.
- **Example:** a Pod with UID 0 can be rejected at creation.
- **Repository:** `kyverno/policies/`.
- **Limit:** policy files must be installed, match the request and run in Enforce mode; source presence is not proof of enforcement.
- **Interview version:** “Kyverno is the deployment-time gate; it validates the Pod request before it becomes a running workload.”

### Tetragon and eBPF

- **What:** Tetragon loads tracing policies that observe selected kernel hooks using eBPF.
- **Why:** runtime signals can show behavior after a container starts.
- **Example:** a policy can observe a selected syscall and emit a structured event with process and Pod context.
- **Repository:** `ebpf-tetragon/policies/`.
- **Limit:** hook names, kernel support, arguments and selectors determine whether a policy attaches and matches. The current set is configured for observation; runtime evidence is still required.
- **Interview version:** “Tetragon connects a configured kernel hook to a selector and an event action; I verify the emitted event before describing the detector as working.”

### Quarantine response

- **What:** the controller reads Tetragon events and labels a Pod; NetworkPolicy then selects Pods by labels.
- **Why:** this separates detection, response decision and network enforcement.
- **Example:** the controller applies `security-status=quarantined` only in `secured-apps`, where the quarantine policy exists.
- **Limit:** a label does not itself block traffic. The CNI must enforce NetworkPolicy and no other matching policy may allow the tested flow.
- **Interview version:** “Tetragon detects, the controller applies a label, and the network plugin enforces matching policy rules; I test traffic before and after the label.”

## Likely questions

**Why do you need an SBOM if you already scan the image?**  
A scan reports known issues according to vulnerability data. An SBOM is the inventory that lets me identify which packages are present and review them later. One is a finding report; the other is a component list.

**Does a valid Cosign signature mean the image is safe?**  
No. It means the signature verifies for that image digest under the configured trust rule. The image can still contain vulnerable or malicious code.

**Why is Kyverno different from Tetragon?**  
Kyverno evaluates Kubernetes API objects at admission time. Tetragon observes selected events in a running system. One controls what may be deployed; the other provides runtime telemetry.

**What was wrong with comparing the argument to commit_creds with zero?**  
That argument is a pointer to a Linux credential structure, not a UID integer. Comparing it with zero does not express “the process is becoming root.” The branch records a `sys_setuid(0)` attempt instead and does not claim the attempt succeeded.

**Does adding the quarantine label isolate the Pod?**  
No. The label only makes selectors match. A NetworkPolicy must select the Pod, the cluster network plugin must enforce policies, and another matching policy must not permit the tested traffic. I test a before/after connection path.

**What can you say about the project today?**  
I can point to the policies, scripts, and the defects corrected on the recovery branch. I only claim live behavior after I have the cluster output showing it.

## CV-specific answers

**Where is Suricata in this project?**  
It is not present in this repository snapshot. The CV lists it in the project stack, so I should remove it from that project entry or point to a separate Suricata lab that I can demonstrate.

**Is Wazuh integrated with the platform?**  
No. I list Wazuh as lab/SC-200 preparation in my SIEM skills, not as part of this Kubernetes project. I would add it to the project only after deploying a manager/agent path and demonstrating an alert from the ingested events.

**What does the CI workflow do?**  
The GitHub Actions workflow checks shell, Python and YAML syntax. It does not build, scan, publish or sign a container image, so I should not describe Trivy, Syft and Cosign as running in CI yet.

## Study loop

For each demo: understand the goal, build or apply the existing component, execute one controlled action, observe its output, then explain what the output proves and what it does not prove.
