#!/usr/bin/env bash
# ============================================================
# vm-zoo — one-command runner
# Usage:  ./run-all.sh
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/config.sh"

step() { echo; echo "═══════════════════════════════════════"; echo "  $*"; echo "═══════════════════════════════════════"; }

step "0 / 5 — Checking dependencies"
bash "${SCRIPT_DIR}/scripts/00-check-deps.sh"

step "1 / 5 — Creating SSH key + libvirt network"
bash "${SCRIPT_DIR}/scripts/01-create-network.sh"

step "2 / 5 — Setting up NFS share on host"
bash "${SCRIPT_DIR}/scripts/02-create-nfs.sh"

step "3 / 5 — Downloading OS images / ISOs"
bash "${SCRIPT_DIR}/scripts/03-download-isos.sh"

step "4 / 5 — Creating and starting VMs"
bash "${SCRIPT_DIR}/scripts/04-create-vms.sh"

step "Waiting 3 minutes for VMs to boot …"
sleep 180

step "5 / 5 — Running Ansible provisioning"
bash "${SCRIPT_DIR}/scripts/05-provision-ansible.sh"

echo
echo "✓ Lab is up!"
echo "  Ubuntu  http://${UBUNTU_IP}"
echo "  FreeBSD http://${FREEBSD_IP}"
echo "  Windows http://${WIN10_IP}"
echo
echo "SSH:      ssh -i ${SSH_KEY} ${LAB_USER}@<ip>"
echo "Snapshots: bash scripts/06-snapshots.sh"
