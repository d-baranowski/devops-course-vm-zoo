#!/usr/bin/env bash
# ============================================================
# 06-snapshots.sh — Create a clean snapshot of each running VM
# Run AFTER provisioning is complete and VMs are fully up.
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

SNAP_NAME="post-provision-$(date +%Y%m%d-%H%M%S)"
SNAP_DESC="vm-zoo clean state after full provisioning"

snapshot_vm() {
    local vm="$1"
    if virsh dominfo "${vm}" &>/dev/null; then
        if virsh domstate "${vm}" | grep -q "running"; then
            echo "Snapshotting ${vm} → ${SNAP_NAME} …"
            virsh snapshot-create-as "${vm}" \
                --name "${SNAP_NAME}" \
                --description "${SNAP_DESC}" \
                --atomic
            echo "  OK — $(virsh snapshot-info "${vm}" "${SNAP_NAME}" | grep "Creation Time")"
        else
            echo "SKIP: ${vm} is not running (state: $(virsh domstate "${vm}"))"
        fi
    else
        echo "SKIP: ${vm} does not exist"
    fi
}

snapshot_vm ubuntu-vm
snapshot_vm freebsd-vm
snapshot_vm win10-vm

echo
echo "Snapshot '${SNAP_NAME}' created on all running VMs."
echo
echo "To revert later:"
echo "  virsh snapshot-revert <vm-name> ${SNAP_NAME}"
echo
echo "To list snapshots:"
echo "  virsh snapshot-list --all ubuntu-vm"
echo "  virsh snapshot-list --all freebsd-vm"
echo "  virsh snapshot-list --all win10-vm"
