# Verification report

This report separates CI checks from live-cluster behavior. The authoring environment has no access to the user's K3s cluster, so current-head runtime scenarios remain NOT VERIFIED until run there.

## Evidence on main

| Area | CI or static result | Live runtime result | Scope and limitations |
|---|---|---|---|
| Shell and YAML | PASS: shell syntax and yamllint passed in repository validation | NOT VERIFIED on current head | YAML lint checks syntax, not Kyverno admission behavior |
| Kyverno | Policies retained for Pods and Deployments; policy YAML passed yamllint. Static: evaluated the five ValidatingPolicies and the ImageValidatingPolicy against the scenario resources with Kyverno CLI v1.20.0; the deny and allow outcomes match the scenario expectations. | NOT VERIFIED on current head | CLI evaluation does not exercise the cluster admission webhook. Run admission scenarios against the deployed Kyverno version |
| Tetragon | Four observational TracingPolicies retained | NOT VERIFIED on current head; earlier user-reported test passed before the refocus | Detection depends on kernel hooks and exporter configuration; no claim of SIGKILL enforcement |
| Suricata | PASS: Suricata 8.0.8 config and custom rule validation; Kustomize render passed in CI | NOT VERIFIED on a live K3s node | IDS only; AF_PACKET capture scoped to same-node Pod traffic on `cni0` |
| Trivy | PASS: image scan completed in the main-branch supply-chain workflow | N/A | HIGH/CRITICAL findings fail the workflow |
| Syft | PASS: SPDX SBOM generated and uploaded as a CI artifact | N/A | Artifact retention follows GitHub Actions settings |
| Cosign | PASS: keyless signing and verification completed in the main-branch supply-chain workflow | N/A | Verification identity is tied to the configured GitHub Actions workflow |

## Commands for live verification

    make all
    ./scenarios/02-test-kyverno-prevention.sh
    ./scenarios/03-test-supply-chain-verification.sh
    ./scenarios/01-test-tetragon-detection.sh
    ./suricata/validate-config.sh
    ./suricata/test-suricata-detection.sh

The Suricata detection scenario sends a test HTTP request and checks the resulting EVE JSON alert. Replace NOT VERIFIED only after the relevant command succeeds on the target cluster.
