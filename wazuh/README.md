# Wazuh integration

This adds the separate Wazuh OVA to the lab as a SIEM. Wazuh is not installed inside Kubernetes.

## Data flow

```text
K3s node (Kali)
  ├─ Tetragon export-stdout container logs ──> Wazuh agent ──> Wazuh manager
  └─ k3s.service journald logs ──────────────> Wazuh agent ──> Wazuh manager
                                                       └──────> Wazuh dashboard alerts
```

The manager-side shared configuration targets only the agent named `kali-k3s`. Tetragon JSON export is limited to `PROCESS_KPROBE` events to reduce volume. The `tetra` gRPC stream used by existing tests is unchanged. Custom Wazuh rules create alerts for the four repository Tetragon policy names. The integration collects selected k3s journal messages; it does not add custom k3s rules.

## Apply it

### 1. Update the Tetragon JSON exporter on Kali

From the repository checkout on Kali:

```bash
git pull --ff-only origin recovery/48-hour-devsecops
bash wazuh/configure-tetragon-export.sh
```

The script updates the existing Helm release and waits for the Tetragon DaemonSet rollout. It preserves the lab's disabled ServiceMonitor setting.

### 2. Add the agent config and alert rules on the Wazuh VM

From the Wazuh VM's SSH session, run:

```bash
curl -fsSL https://raw.githubusercontent.com/hamzahanich/devsecops-cloudnative-platform/recovery/48-hour-devsecops/wazuh/install-server.sh | sudo bash
```

The installer backs up existing group/rule files, validates the shared agent config and Wazuh rules, then restarts the manager. The Wazuh manager sends the new `default` group config to the `kali-k3s` agent; the Linux agent applies it automatically.

## Verify event ingestion

On Kali, run the existing controlled Tetragon scenario:

```bash
bash scenarios/01-test-tetragon-detection.sh
```

In Wazuh, open **Threat Hunting → Events**, select agent **kali-k3s**, set the time range to the last 15 minutes, and search for `detect-sensitive-file-access`. A matching alert demonstrates that the Tetragon event reached Wazuh and matched the custom rule.

## Scope and limitations

- This is a lab integration using the Wazuh OVA, a Wazuh agent on the K3s node, central agent configuration, and local alert rules.
- The log path expects the K3s container log symlink for Tetragon's `export-stdout` container under `/var/log/containers`.
- Policy names are matched in the raw container log line; no custom JSON decoder is required.
- Tetragon emits observation events here. These rules do not enforce, quarantine, or kill processes.
- Confirm the generated Wazuh alert in the dashboard before adding an end-to-end Tetragon-to-Wazuh claim to a CV.
