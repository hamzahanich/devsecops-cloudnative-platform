# Known limitations and audit results

## Verification status

The current `kubectl` context was queried with `kubectl get nodes -o wide`; the configured localhost API endpoint refused the connection. A live cluster is not available in this environment.

The French and English PFE CV sources were inspected along with the repository at baseline commit `34e32d5` and recovery branch `recovery/48-hour-devsecops`. GitHub Actions run 22 passed shell syntax, controller Python syntax and YAML lint on earlier commit `a0b8fceb`, after a trailing-whitespace fix. The final scenario-script edits postdate that run. The current `kubectl` context points to a local API endpoint that refused the connection. No Kubernetes runtime behavior or image build/scan/sign was verified. No live policy, signature, Tetragon event, controller response, network isolation or Prometheus alert is marked verified.

## Findings corrected on this branch

- Removed the comparison of the `commit_creds` pointer argument to integer zero. That argument is a credential-structure pointer, not a UID. The replacement records a `sys_setuid(0)` attempt and does not claim the attempt succeeded.
- Changed syscall hook names from `sys_enter_*` to Tetragon's canonical `sys_*` naming and marked them as syscall hooks.
- Removed Tetragon SIGKILL actions from the suspicious-exec and namespace policies until attachment, selector scope and impact have been demonstrated.
- Scoped controller quarantine to `secured-apps`, where the quarantine NetworkPolicy exists.
- Replaced cluster-wide Pod patch permissions with a Role for Tetragon log access in `kube-system` and a Role for Pod patching in `secured-apps`.
- Added an in-cluster kubeconfig using the mounted ServiceAccount token and CA certificate, so the controller's kubectl calls have an explicit API endpoint and credentials.
- Excluded quarantined Pods from the normal DNS/HTTP/monitoring allow policy. NetworkPolicies combine permitted traffic across policies, so one policy cannot cancel an allow from another matching policy.
- Changed demo scripts to fail when expected evidence is absent. The Tetragon scenario correlates recent output with its test Pod; the network scenario checks its label and DNS before/after.

## Remaining limitations

- Suricata is named in the CV project claim, but no Suricata configuration or test exists in this repository snapshot.
- The Wazuh OVA and Kali agent are live in the lab. This branch now includes Wazuh agent collection for Tetragon export-stdout and k3s.service journald logs, plus policy-specific alert rules. The end-to-end Tetragon-to-Wazuh alert still needs the post-configuration scenario run and dashboard verification.
- Tetragon policies and controller event parsing have not been loaded or exercised on a live K3s kernel.
- The quarantine NetworkPolicy remains scoped to `secured-apps`; the controller deliberately skips other namespaces.
- The controller installs an unpinned kubectl package at container start and has no pinned custom image. This is not reproducible enough for a production control.
- The Trivy script now writes JSON and gates HIGH/CRITICAL findings, but has not been run on an image. `make all` does not invoke the separate supply-chain target.
- `supply-chain/ci-pipeline.yaml` is outside GitHub's workflow directory. The added Actions workflow only validates shell, Python and YAML syntax; it does not build, scan, publish or sign an image.
- Kyverno admission behavior, signature verification with a real image, NetworkPolicy enforcement, Prometheus targets and alerts remain untested.
- The current Tetragon policy 01 records only a UID-zero `setuid` attempt. It does not detect every credential-changing path or prove successful privilege escalation.
- The quarantine demo uses a manual test trigger and local Kubernetes credentials. It does not yet prove that a Tetragon event reaches the in-cluster controller or that its ServiceAccount can patch a Pod.
- The network demo tests DNS as one egress path; it does not test ingress and egress from multiple namespaces.
- Prometheus and Grafana are not a tested SIEM integration.

## Actions before interview claims

1. Run the demonstrations in [demo-runbook.md](demo-runbook.md) and retain actual outputs.
2. Keep Suricata and Wazuh distinct from this repo unless separate evidence or a tested integration is added.
3. Update CV outcome wording only after the corresponding behavior is observed.
