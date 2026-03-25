#!/usr/bin/env bash
# ============================================================
# vm-zoo lab — single configuration file
# Edit this file, then run:  ./run-all.sh
# ============================================================

# Absolute path to the lab directory (do not change)
LAB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Always use system libvirt (required for bridge-based networks like virbr10)
export LIBVIRT_DEFAULT_URI="qemu:///system"

# ── Network ──────────────────────────────────────────────────
LAB_NET_NAME="lab-net"
LAB_NET_BRIDGE="virbr10"
LAB_NET_GW="192.168.100.1"
LAB_NET_MASK="255.255.255.0"

# Fixed IPs delivered via DHCP MAC reservation
UBUNTU_IP="192.168.100.10"
UBUNTU_MAC="52:54:00:aa:00:01"

FREEBSD_IP="192.168.100.11"
FREEBSD_MAC="52:54:00:aa:00:02"

WIN10_IP="192.168.100.12"
WIN10_MAC="52:54:00:aa:00:03"

# ── Storage paths ─────────────────────────────────────────────
VM_DISK_DIR="/var/lib/libvirt/images"
ISO_DIR="${LAB_DIR}/isos"
KEY_DIR="${LAB_DIR}/keys"
NFS_EXPORT_DIR="/srv/shared"

# ── VM sizing ─────────────────────────────────────────────────
UBUNTU_RAM_MB=2048
UBUNTU_VCPUS=2
UBUNTU_DISK_GB=20

FREEBSD_RAM_MB=2048
FREEBSD_VCPUS=2
FREEBSD_DISK_GB=20

WIN10_RAM_MB=4096
WIN10_VCPUS=2
WIN10_DISK_GB=40

# ── Credentials ───────────────────────────────────────────────
LAB_USER="labadmin"
LAB_PASSWORD="Lab@dmin123!"    # ← change before any shared/production use

SSH_KEY="${KEY_DIR}/lab_rsa"
SSH_PUB_KEY="${KEY_DIR}/lab_rsa.pub"

# ── ISO / image URLs ──────────────────────────────────────────
# Ubuntu 22.04 LTS cloud image (no installer needed)
UBUNTU_IMAGE_URL="https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"

# Preferred FreeBSD VM QCOW2 image (if stale, script auto-discovers latest RELEASE)
FREEBSD_IMAGE_URL="https://download.freebsd.org/releases/VM-IMAGES/14.4-RELEASE/amd64/Latest/FreeBSD-14.4-RELEASE-amd64-BASIC-CLOUDINIT-ufs.qcow2.xz"

# VirtIO drivers for Windows guests on KVM
VIRTIO_ISO_URL="https://fedorapeople.org/groups/virt/virtio-win/direct-downloads/stable-virtio/virtio-win.iso"

# Windows 10 ISO — must be downloaded manually from Microsoft and placed at:
#   isos/Win10_22H2_English_x64.iso
# Download: https://www.microsoft.com/en-us/software-download/windows10ISO
WIN10_ISO="${ISO_DIR}/Win10_22H2_English_x64.iso"
