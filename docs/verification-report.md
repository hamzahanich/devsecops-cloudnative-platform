# Rapport de vérification

Date: 19 décembre 2026.

Ce rapport sépare validation statique, exécution CI historique et tests Kubernetes réels.

## Résultats numériques

| Domaine | Tests | Passés | Échoués | Résultat réel |
|---|---:|---:|---:|---|
| Syntaxe shell | 14 | 14 | 0 | PASS |
| YAML / yamllint | 1 commande sur les répertoires configurés | 1 | 0 | PASS avec avertissements de longueur de ligne |
| Configuration Suricata | 1 | 1 | 0 | PASS, 1 règle chargée |
| Build Docker | 1 | 1 | 0 | PASS, image `secured-app:demo` créée |
| Trivy GitHub Actions | 1 | 1 | 0 | 0 HIGH, 0 CRITICAL sur le run 50496352607 |
| Syft GitHub Actions | 1 | 1 | 0 | 9 packages |
| Kyverno Kind live | 9 | 9 | 0 | 6 refus de sécurité, 2 workloads conformes admis, 1 image unsigned refusée |
| Tetragon Kind live | 1 | 0 | 1 | 0 événement détecté après installation réelle |
| Suricata Kind live | 1 | 0 | 1 | HTTP 200, 0 alerte SID 1000001 dans EVE |
| Signature Cosign GitHub Actions | 1 | 1 | 0 | Signature keyless signée puis vérifiée |

## Runs GitHub Actions de référence

| Run | Résultat | Preuve |
|---|---|---|
| `50496352607` Supply chain security | PASS | Trivy 0 HIGH/0 CRITICAL, SBOM 9 packages, Cosign sign + verify |
| `50497817299` Kubernetes runtime validation | FAIL global | Kind PASS, Kyverno 9/9 PASS, Suricata 0/1 alert, Tetragon 0/1 event |

## Supply chain

Scan local:
- Trivy 0.77.0 contre l’image Docker exportée.
- Résultat: 6 HIGH, 0 CRITICAL, toutes liées à `stdlib` Go 1.27.4.
- Le workflow utilise désormais Go 1.27.5 explicitement afin de supprimer ces CVE.
- `supply-chain/reports/trivy-vuln-report.json` contient le résultat brut local.

SBOM:
- Syft 1.58.0.
- 9 packages déclarés dans SPDX.
- Les fichiers générés sont sous `supply-chain/reports/`.

GHCR / Cosign:
- Le manifeste GitHub `ghcr.io/hamzahanich/devsecops-cloudnative-platform/secured-app:5e718a630ed39568ab3267439ef82761a0f501dd` est accessible.
- Le workflow principal réussi `48796281808` a publié et signé l’image, puis exécuté sa vérification Cosign.
- La vérification locale a échoué avant vérification de signature à cause du DNS Sigstore (`tuf-repo-cdn.sigstore.dev`).

## GitHub Actions

| Run | Branche | Résultat | Importance |
|---|---|---|---|
| Repository validation `48796281772` | main | success | validation shell/YAML |
| Supply chain `48796281808` | main | success | build, Trivy, SBOM, push, signature et vérification |
| Repository validation branche `fix/runtime-audit` `49768772340` | fix/runtime-audit | success | validation repository |
| Supply chain branche `fix/runtime-audit` `49768772531` | fix/runtime-audit | failure | Trivy a trouvé 5 HIGH fixées dans Go 1.27.5 |

## Tests Kubernetes

Les deux tentatives de créer un cluster local (K3d puis Kind) ont échoué à cause de l’infrastructure Docker/infrastructure réseau de l’environnement:
- K3d n’a pas terminé la préparation DNS K3s.
- Kind a échoué dans le démarrage du kubelet avec des contrôles cgroup/iptables.

Les commandes exactes sont dans `docs/demo-runbook.md`. Ne pas remplacer les résultats live par les scripts statiques.

## Commandes live

    make all
    ./scenarios/02-test-kyverno-prevention.sh
    ./scenarios/03-test-supply-chain-verification.sh
    ./scenarios/01-test-tetragon-detection.sh
    ./suricata/validate-config.sh
    ./suricata/test-suricata-detection.sh

The Suricata detection scenario sends a test HTTP request and checks the resulting EVE JSON alert. Replace NOT VERIFIED only after the relevant command succeeds on the target cluster.
