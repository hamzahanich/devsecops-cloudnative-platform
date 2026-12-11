# Supply-chain workflow

## Local build, scan and SBOM

From the repository root, run:

    make supply-chain IMAGE=secured-app:demo

This builds the demo image, runs the Trivy HIGH/CRITICAL scan, and writes SPDX and CycloneDX reports under supply-chain/reports/. A Trivy finding at the configured threshold returns a failure.

The scripts do not sign local images. Signing is handled by GitHub Actions so the identity in the Kyverno policy matches the signer.

## GitHub Actions

The active workflow is .github/workflows/supply-chain.yml:

- On pull requests it builds the image, fails on configured HIGH/CRITICAL Trivy findings, creates an SPDX SBOM, and uploads it as a workflow artifact.
- On pushes to main it does those steps, pushes the image to GHCR under its commit SHA, signs it with Cosign keyless signing via GitHub OIDC, and verifies the signature.
- The policy trusts only the exact supply-chain.yml workflow subject on refs/heads/main with issuer https://token.actions.githubusercontent.com.

No private key or password is stored in the repository. The workflow needs the repository's normal GITHUB_TOKEN package permission and OIDC id-token permission. If a scan fails, no image is published or signed. Pull requests do not publish or sign images.

To test admission of a signed artifact, copy the SHA image reference from a successful main workflow and run:

    SIGNED_IMAGE=ghcr.io/hamzahanich/devsecops-cloudnative-platform/secured-app:<commit-sha> ./scenarios/03-test-supply-chain-verification.sh

The package must be readable by the cluster's Kyverno controller. If GHCR keeps the package private, make it public or configure registry credentials in the ImageValidatingPolicy before testing.
