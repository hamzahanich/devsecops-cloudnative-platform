SHELL := /bin/bash
IMAGE ?= secured-app:demo

.PHONY: all help cluster tetragon kyverno network suricata supply-chain monitoring test clean status

all: cluster tetragon kyverno network suricata

help:
	@echo "K3s Kubernetes security demo targets:"
	@echo "  make all          - Install K3s, Tetragon, Kyverno, policies and Suricata"
	@echo "  make cluster      - Install/harden local K3s"
	@echo "  make tetragon     - Install Tetragon and its four observation policies"
	@echo "  make kyverno      - Install Kyverno and admission policies"
	@echo "  make network      - Apply default-deny and explicit allow NetworkPolicies"
	@echo "  make suricata     - Install the Suricata cni0 IDS sensor"
	@echo "  make supply-chain - Build, scan and create an SBOM for the demo image"
	@echo "  make monitoring   - Optional Prometheus and Grafana metrics stack"
	@echo "  make status       - Show component health"
	@echo "  make test         - Run Kyverno, Tetragon, signature and Suricata scenarios"
	@echo "  make clean        - Remove short-lived test namespaces and Pods"

cluster:
	@bash cluster/install-k3s.sh

tetragon:
	@bash ebpf-tetragon/install-tetragon.sh

kyverno:
	@bash kyverno/install-kyverno.sh

network:
	@kubectl create namespace secured-apps --dry-run=client -o yaml | kubectl apply -f -
	@kubectl apply -f network-security/default-deny-all.yaml
	@kubectl apply -f network-security/allow-dns-and-monitoring.yaml

suricata:
	@bash suricata/install-suricata.sh

supply-chain:
	@CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o supply-chain/secured-app ./supply-chain
	@docker build -f supply-chain/Dockerfile.demo -t "$(IMAGE)" .
	@bash supply-chain/scan-trivy.sh "$(IMAGE)"
	@bash supply-chain/generate-sbom.sh "$(IMAGE)"
	@echo "Cosign keyless signing and verification run on pushes to main in GitHub Actions."

monitoring:
	@bash monitoring/install-monitoring.sh

status:
	@bash scripts/status.sh

test:
	@bash scenarios/01-test-tetragon-detection.sh
	@bash scenarios/02-test-kyverno-prevention.sh
	@bash scenarios/03-test-supply-chain-verification.sh
	@bash suricata/test-suricata-detection.sh

clean:
	@kubectl delete namespace test-runtime-security test-zero-trust tetragon-test suricata-test --ignore-not-found
	@kubectl delete pod compromised-candidate unsigned-image-pod -n secured-apps --ignore-not-found
