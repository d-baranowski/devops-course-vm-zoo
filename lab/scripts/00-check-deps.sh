#!/usr/bin/env bash
# ============================================================
# 00-check-deps.sh — verify all required tools are installed
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

ok()   { echo "  [OK]  $*"; }
fail() { echo "  [MISSING] $*"; MISSING=$((MISSING+1)); }

MISSING=0

echo "Checking required commands …"
for cmd in virsh virt-install virt-customize qemu-img ansible ansible-galaxy genisoimage wget curl; do
    command -v "$cmd" &>/dev/null && ok "$cmd" || fail "$cmd"
done

echo
echo "Checking libvirt URI …"
if [[ "${LIBVIRT_DEFAULT_URI:-}" == "qemu:///system" ]]; then
    ok "LIBVIRT_DEFAULT_URI=${LIBVIRT_DEFAULT_URI}"
else
    fail "LIBVIRT_DEFAULT_URI is not qemu:///system"
fi

echo
echo "Checking libvirt daemon …"
if systemctl is-active --quiet libvirtd || systemctl is-active --quiet virtqemud || systemctl is-active --quiet libvirtd.socket || systemctl is-active --quiet virtqemud.socket; then
    ok "libvirt daemon is running"
else
    echo "  [WARN] libvirt service appears inactive (may still work via socket activation)"
fi

echo
echo "Checking user group membership …"
if id -nG | grep -qw "libvirt"; then
    ok "user is in 'libvirt' group"
else
    echo "  [WARN] user is NOT in 'libvirt' group in this shell"
fi

echo
echo "Checking libvirt socket access …"
if virsh -c qemu:///system uri &>/dev/null; then
    ok "current shell can access qemu:///system"
else
    fail "current shell cannot access qemu:///system (run: sudo usermod -aG libvirt,kvm \$USER && newgrp libvirt)"
fi

echo
if [[ $MISSING -gt 0 ]]; then
    echo "ERROR: $MISSING prerequisite(s) missing. Install them with:"
    echo
    echo "  sudo apt update && sudo apt install -y \\"
    echo "    qemu-kvm libvirt-daemon-system libvirt-clients virtinst \\"
    echo "    libguestfs-tools cloud-image-utils genisoimage wget curl ansible"
    echo
    echo "  sudo usermod -aG libvirt,kvm \$USER && newgrp libvirt"
    echo "  sudo systemctl enable --now libvirtd"
    exit 1
fi

echo "All prerequisites satisfied."
