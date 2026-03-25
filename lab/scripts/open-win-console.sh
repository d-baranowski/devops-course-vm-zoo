#!/usr/bin/env bash
set -euo pipefail

VM_NAME="win10-vm"
URI="qemu:///system"

if ! command -v virsh >/dev/null 2>&1; then
  echo "virsh is not installed"
  exit 1
fi

if ! command -v virt-viewer >/dev/null 2>&1; then
  echo "virt-viewer is not installed"
  echo "Install with: sudo apt install -y virt-viewer"
  exit 1
fi

# Run all libvirt actions in libvirt group context
sg libvirt -c "virsh -c ${URI} dominfo ${VM_NAME}" >/dev/null 2>&1 || {
  echo "VM ${VM_NAME} not found in ${URI}"
  exit 1
}

STATE="$(sg libvirt -c "virsh -c ${URI} domstate ${VM_NAME}" | tr -d '\r')"
if ! echo "${STATE}" | grep -qi running; then
  echo "Starting ${VM_NAME}..."
  sg libvirt -c "virsh -c ${URI} start ${VM_NAME}" >/dev/null
fi

echo "Opening console for ${VM_NAME} via ${URI}..."
sg libvirt -c "virt-viewer --connect ${URI} ${VM_NAME}"
