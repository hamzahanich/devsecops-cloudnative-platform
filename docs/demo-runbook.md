# Demo runbook

These commands are prepared for a Linux/K3s environment with the repository checked out. They were not run during this source-only audit. Record actual output before marking any demo passed.

## 0. Record the environment

```bash
git rev-parse HEAD
git status --short
kubectl version --short
kubectl get nodes -o wide
```

Confirm the cluster and required controllers before applying test resources:

```bash
kubectl get pods -A
kubectl get crd | grep -E 'tracingpolicies|clusterpolicies'
```

## 1. Image scan and SBOM

Build the demo image, then run the scripts against the exact local image tag:

```bash
IMAGE=localhost:5000/secured-app:demo
docker build -f supply-chain/Dockerfile.demo -t "$IMAGE" .
docker push "$IMAGE"
./supply-chain/scan-trivy.sh "$IMAGE"
./supply-chain/generate-sbom.sh "$IMAGE"
ls -lh supply-chain/reports/
```

Expected evidence: Trivy JSON output and non-empty SPDX and CycloneDX files. Inspect the Trivy exit behavior before calling it a CI gate.

## 2. Sign and verify

Generate or provide the matching private key, then sign and verify the same image:

```bash
./supply-chain/generate-keys.sh
./supply-chain/sign-image.sh "$IMAGE"
cosign verify --key supply-chain/keys/cosign.pub "$IMAGE"
```

Prerequisite: a registry reachable at `localhost:5000` and configured for the local Docker/Cosign clients. Ensure the public key embedded in `kyverno/policies/06-verify-image-cosign.yaml` matches the generated key before testing admission. Expected evidence: Cosign verifies the same image reference. A valid signature establishes signer integrity, not that the image is benign.

## 3. Kyverno admission

```bash
kubectl apply -f kyverno/policies/
./scenarios/02-test-kyverno-prevention.sh
./scenarios/03-test-supply-chain-verification.sh
```

Expected evidence: each unsafe Pod is rejected with the named policy in the denial, the script exits nonzero on a missing denial, and a compliant Pod can be admitted. The current scenario checks root, filesystem and latest-tag cases; add a compliant Pod case before presenting both positive and negative admission outcomes.

## 4. Tetragon event

```bash
kubectl -n kube-system get ds -l app.kubernetes.io/name=tetragon
kubectl get tracingpolicies
./scenarios/01-test-tetragon-detection.sh
```

Expected evidence: a recent JSON event containing the sensitive path. Current scenario does not claim that suspicious-executable SIGKILL enforcement passed. Tetragon policy installation and selectors must be verified on the target kernel.

## 5. Quarantine and NetworkPolicy

```bash
make network
./scenarios/04-test-network-quarantine.sh
```

The scenario manually invokes the controller's test trigger using the local user's Kubernetes credentials. It validates the label and a DNS before/after path; it does not prove that a Tetragon event reaches the in-cluster controller or that its service-account RBAC works. The in-cluster controller setup is part of `make network`.


The scenario requires DNS to work before the label and fail after it. If it does not, record the CNI/network-policy implementation and inspect all policies selecting the Pod before claiming isolation.

Note: `make all` does not run the separate `supply-chain` target. Run the image build/scan/SBOM/signing steps independently.

## 6. Monitoring

```bash
make monitoring
kubectl -n monitoring get pods
kubectl -n monitoring get prometheusrules
kubectl -n monitoring get servicemonitors
```

Expected evidence: ready Prometheus/Grafana workloads, loaded rules and healthy scrape targets. A PrometheusRule manifest alone does not prove an alert fired.

## Evidence log

For each demo, save the exact command, exit status, relevant output, cluster version and date. Never replace missing output with a PASS line.
