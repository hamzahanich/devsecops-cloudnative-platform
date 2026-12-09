#!/usr/bin/env bash
set -euo pipefail

OSSEC_ROOT="${WAZUH_HOME:-/var/ossec}"
SHARED_DIR="$OSSEC_ROOT/etc/shared/default"
RULE_DIR="$OSSEC_ROOT/etc/rules"
AGENT_CONF="$SHARED_DIR/agent.conf"
RULE_FILE="$RULE_DIR/100-wazuh-tetragon_rules.xml"
STAMP="$(date +%Y%m%d%H%M%S)"
AGENT_BACKUP="$AGENT_CONF.bak.$STAMP"
RULE_BACKUP="$RULE_FILE.bak.$STAMP"
AGENT_TMP="$SHARED_DIR/.agent.conf.wazuh-tmp"
RULE_TMP="$RULE_DIR/.100-wazuh-tetragon_rules.xml.tmp"
RAW_BASE="https://raw.githubusercontent.com/hamzahanich/devsecops-cloudnative-platform/recovery/48-hour-devsecops/wazuh"

if [[ "$(id -u)" -ne 0 ]]; then
  echo "Run this installer as root (for example: curl ... | sudo bash)." >&2
  exit 1
fi

if [[ ! -x "$OSSEC_ROOT/bin/verify-agent-conf" || ! -x "$OSSEC_ROOT/bin/wazuh-analysisd" ]]; then
  echo "Wazuh manager tools were not found under $OSSEC_ROOT." >&2
  exit 1
fi

mkdir -p "$SHARED_DIR" "$RULE_DIR"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR" "$AGENT_TMP" "$RULE_TMP"' EXIT

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]:-/dev/null}")" 2>/dev/null && pwd || true)"
if [[ -n "$SCRIPT_DIR" && -r "$SCRIPT_DIR/server/agent.conf" && -r "$SCRIPT_DIR/server/tetragon_rules.xml" ]]; then
  cp "$SCRIPT_DIR/server/agent.conf" "$WORK_DIR/agent.conf"
  cp "$SCRIPT_DIR/server/tetragon_rules.xml" "$WORK_DIR/tetragon_rules.xml"
else
  curl -fsSL "$RAW_BASE/server/agent.conf" -o "$WORK_DIR/agent.conf"
  curl -fsSL "$RAW_BASE/server/tetragon_rules.xml" -o "$WORK_DIR/tetragon_rules.xml"
fi

if [[ -f "$AGENT_CONF" ]]; then
  cp -a "$AGENT_CONF" "$AGENT_BACKUP"
  cp "$AGENT_CONF" "$AGENT_TMP"
else
  : > "$AGENT_TMP"
fi

if ! grep -Fq 'WAZUH-TETRAGON-K3S-INTEGRATION' "$AGENT_TMP"; then
  printf '\n' >> "$AGENT_TMP"
  cat "$WORK_DIR/agent.conf" >> "$AGENT_TMP"
fi
chown wazuh:wazuh "$AGENT_TMP"
chmod 660 "$AGENT_TMP"

"$OSSEC_ROOT/bin/verify-agent-conf" -f "$AGENT_TMP"

if [[ -f "$RULE_FILE" ]]; then
  cp -a "$RULE_FILE" "$RULE_BACKUP"
fi
install -o wazuh -g wazuh -m 640 "$WORK_DIR/tetragon_rules.xml" "$RULE_TMP"
mv "$AGENT_TMP" "$AGENT_CONF"
mv "$RULE_TMP" "$RULE_FILE"

if ! "$OSSEC_ROOT/bin/wazuh-analysisd" -t; then
  echo "Wazuh rejected the integration rules; restoring the previous files." >&2
  if [[ -f "$AGENT_BACKUP" ]]; then
    cp -a "$AGENT_BACKUP" "$AGENT_CONF"
  else
    rm -f "$AGENT_CONF"
  fi
  if [[ -f "$RULE_BACKUP" ]]; then
    cp -a "$RULE_BACKUP" "$RULE_FILE"
  else
    rm -f "$RULE_FILE"
  fi
  exit 1
fi

systemctl restart wazuh-manager
echo "Wazuh manager restarted. The default group configuration will be sent to agent kali-k3s."
echo "Backups: $AGENT_BACKUP (if the group file existed), $RULE_BACKUP (if the rule file existed)."
