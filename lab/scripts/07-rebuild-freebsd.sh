#!/usr/bin/env bash
# ============================================================
# 07-rebuild-freebsd.sh — Recreate only the FreeBSD VM
# after switching provisioning method (cloud-init)
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

echo "Destroying existing freebsd-vm if present ..."
virsh -c "${LIBVIRT_DEFAULT_URI}" destroy freebsd-vm 2>/dev/null || true
virsh -c "${LIBVIRT_DEFAULT_URI}" undefine freebsd-vm --remove-all-storage 2>/dev/null || true
sudo rm -f "${VM_DISK_DIR}/freebsd-vm.qcow2"

echo "Refreshing FreeBSD base image to cloud-init variant ..."
rm -f "${ISO_DIR}/FreeBSD-amd64.qcow2" "${ISO_DIR}/FreeBSD-amd64.qcow2.xz"
bash "${SCRIPT_DIR}/scripts/03-download-isos.sh"

echo "Recreating freebsd-vm with cloud-init ..."
bash "${SCRIPT_DIR}/scripts/04-create-vms.sh"

echo "Done. Verify SSH with:"
echo "  ssh -i ${SSH_KEY} root@${FREEBSD_IP}"
