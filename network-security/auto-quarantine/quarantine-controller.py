#!/usr/bin/env python3
"""
Consumes Tetragon JSON events and labels suspicious workloads in the namespace
where the quarantine NetworkPolicy is installed.
"""

import argparse
import json
import logging
import os
import signal
import subprocess

LOG_FORMAT = "%(asctime)s [%(levelname)s] %(name)s: %(message)s"
logging.basicConfig(level=logging.INFO, format=LOG_FORMAT)
logger = logging.getLogger("quarantine-controller")

QUARANTINE_NAMESPACE = "secured-apps"
SUSPICIOUS_BINARIES = {
    "nmap", "nc", "netcat", "socat", "tcpdump", "wireshark", "tshark", "su"
}
SENSITIVE_TARGETS = {"/etc/shadow", "/etc/sudoers", "/root/.ssh"}
IGNORABLE_NAMESPACES = {"kube-system", "kyverno", "monitoring"}
running = True


def handle_shutdown(signum, frame):
    global running
    logger.info("Shutdown signal received (signal %s).", signum)
    running = False


signal.signal(signal.SIGINT, handle_shutdown)
signal.signal(signal.SIGTERM, handle_shutdown)


def isolate_pod(namespace: str, pod_name: str, reason: str, dry_run: bool = False):
    if namespace != QUARANTINE_NAMESPACE:
        logger.warning(
            "Skipping quarantine for %s/%s: no quarantine policy is managed there.",
            namespace,
            pod_name,
        )
        return

    logger.warning("Threat detected on %s/%s - Reason: %s", namespace, pod_name, reason)
    if dry_run:
        logger.info("[DRY-RUN] Would label pod security-status=quarantined")
        return

    cmd = [
        "kubectl", "label", "pod", pod_name,
        "-n", namespace,
        "security-status=quarantined",
        "--overwrite",
    ]
    try:
        subprocess.run(cmd, capture_output=True, text=True, check=True)
        logger.info("Quarantine label applied to %s/%s", namespace, pod_name)
    except subprocess.CalledProcessError as err:
        logger.error("Failed to label pod %s/%s: %s", namespace, pod_name, err.stderr.strip())


def parse_and_evaluate(line: str, dry_run: bool = False):
    line = line.strip()
    if not line:
        return

    try:
        event = json.loads(line)
    except json.JSONDecodeError:
        logger.debug("Ignoring non-JSON Tetragon output.")
        return

    process_event = event.get("process_exec") or event.get("process_kprobe")
    if not process_event:
        return

    proc = process_event.get("process", {})
    binary = proc.get("binary", "")
    args = proc.get("arguments", "")
    pod_info = proc.get("pod", {})
    if not pod_info:
        return

    pod_name = pod_info.get("name")
    namespace = pod_info.get("namespace", "default")
    if not pod_name or namespace in IGNORABLE_NAMESPACES:
        return

    if os.path.basename(binary) in SUSPICIOUS_BINARIES:
        isolate_pod(namespace, pod_name, f"Restricted executable: {binary} {args}", dry_run)
        return

    if any(target in line for target in SENSITIVE_TARGETS):
        isolate_pod(namespace, pod_name, "Sensitive file access", dry_run)


def stream_events(dry_run: bool = False):
    logger.info("Listening for Tetragon events...")
    cmd = [
        "kubectl", "logs", "-n", "kube-system",
        "-l", "app.kubernetes.io/name=tetragon",
        "-c", "export-stdout", "-f",
    ]
    proc = None
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        while running:
            line = proc.stdout.readline()
            if not line:
                if proc.poll() is not None:
                    logger.error("Tetragon log stream exited with status %s.", proc.returncode)
                    break
                continue
            parse_and_evaluate(line, dry_run)
    except Exception:
        logger.exception("Tetragon event stream failed.")
    finally:
        if proc is not None and proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=10)
        logger.info("Event listener stopped.")


def main():
    parser = argparse.ArgumentParser(description="Kubernetes eBPF Dynamic Quarantine Controller")
    parser.add_argument("--dry-run", action="store_true", help="Log actions without modifying resources")
    parser.add_argument("--test-trigger", nargs=2, metavar=("POD", "NAMESPACE"))
    args = parser.parse_args()

    if args.test_trigger:
        pod, namespace = args.test_trigger
        isolate_pod(namespace, pod, "Manual validation trigger test", dry_run=args.dry_run)
    else:
        stream_events(args.dry_run)


if __name__ == "__main__":
    main()
