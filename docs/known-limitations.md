# Known limitations and audit results

## Verification status

This review inspected GitHub source at commit `34e32d5` and changes on `recovery/48-hour-devsecops`. It did not have a local checkout or a running Kubernetes cluster. The new GitHub Actions syntax workflow first failed on trailing whitespace in `ebpf-tetragon/values-tetragon.yaml`. After removing it, run 7 passed shell syntax, controller Python syntax and YAML lint. This does not test Kubernetes runtime behavior or build/scan/sign an image. Therefore no live policy, image-signature, Tetragon, controller, network-connectivity or Prometheus behavior is marked verified.

## Findings corrected on this branch

- Removed the comparison of the `commit_creds` pointer argument to integer zero. That argument is a credential-structure pointer, not a UID. The replacement records a `sys_setuid(0)` attempt and does not claim that the operation succeeded.
- Changed syscall hook names from `sys_enter_*` to Tetragon's canonical `sys_*` naming and changed the syscall flag to true.
- Removed Tetragon SIGKILL actions from the sample suspicious-exec and namespace policies until attachment, selector scope and impact have been demonstrated.
- Scoped controller quarantine to `secured-apps`, where the quarantine NetworkPolicy exists.
- Replaced cluster-wide Pod patch permissions with a Role for Pod log access in `kube-system` and a Role for Pod patching in `secured-apps`.
- Excluded quarantined Pods from the normal DNS/HTTP/monitoring allow policy. NetworkPolicies combine permitted traffic across policies, so a quarantine policy alone cannot cancel an allow from another matching policy.
- Changed demo scripts to fail when expected Kyverno or Tetragon evidence is absent. The network scenario now checks DNS before and after quarantine and checks the label itself.

## Remaining limitations

- The actual CV was not available. The evidence matrix is provisional.
- Suricata is not represented by source/configuration found in this repository snapshot.
- Tetragon policies and controller event parsing have not been loaded or exercised on a live K3s kernel.
- The quarantine NetworkPolicy remains scoped to `secured-apps`; the controller deliberately skips other namespaces.
- The controller deployment installs `kubectl` at container start and has no pinned custom image. This is not reproducible or ideal for a security control.
- The Trivy script ignores the first image scan's exit status with `|| true`. It writes JSON in a second invocation, but the first invocation is not a reliable failure gate.
- The existing `supply-chain/ci-pipeline.yaml` is not under GitHub's workflow directory. The new Actions workflow only validates source syntax; it does not build, scan, publish or sign an image.
- Kyverno admission behavior, signature verification with a real image, NetworkPolicy enforcement, Prometheus targets and alerts all remain untested.
- The current Tetragon policy 01 records a UID-zero setuid attempt. It does not detect all credential-changing paths or prove a successful privilege escalation.
- The current quarantine script tests DNS as a single egress path; it does not yet test ingress and egress from multiple namespaces.
- The project does not include a tested SIEM. Prometheus and Grafana are metrics and dashboard components.

## Actions before interview claims

1. Reconcile [cv-evidence-matrix.md](cv-evidence-matrix.md) against the exact CV.
2. Run the scripts on the target cluster and retain output.
3. Repair any new failures before claiming a component works.
4. Keep unsupported claims out of the project presentation until evidence exists.
