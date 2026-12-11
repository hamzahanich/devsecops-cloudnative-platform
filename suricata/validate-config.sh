#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE="ghcr.io/jasonish/suricata:8.0.8"
command -v docker >/dev/null 2>&1 || { echo "[ERROR] Docker is required."; exit 1; }
docker run --rm \
  --entrypoint suricata \
  -v "$BASE_DIR/suricata/config/suricata.yaml:/etc/suricata/suricata.yaml:ro" \
  -v "$BASE_DIR/suricata/rules:/etc/suricata/rules:ro" \
  "$IMAGE" -T -c /etc/suricata/suricata.yaml
