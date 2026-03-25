#!/usr/bin/env bash
# ============================================================
# 04-create-vms.sh — Create and boot all three VMs
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

vm_exists() { virsh dominfo "$1" &>/dev/null; }

ensure_vm_running() {
    local vm="$1"
    if virsh domstate "${vm}" | grep -qi "running"; then
        echo "${vm} is already running."
    else
        echo "Starting ${vm} …"
        virsh start "${vm}"
    fi
    virsh autostart "${vm}" || true
}

# ─────────────────────────────────────────────────────────────
# 1. Ubuntu VM  — cloud image + cloud-init seed ISO
# ─────────────────────────────────────────────────────────────
echo
echo "── Ubuntu VM ──────────────────────────────────────────"

if vm_exists ubuntu-vm; then
    echo "ubuntu-vm already exists — ensuring it is running."
    ensure_vm_running ubuntu-vm
else
    UBUNTU_DISK="${VM_DISK_DIR}/ubuntu-vm.qcow2"
    UBUNTU_SEED="/tmp/ubuntu-seed.iso"

    # Copy + resize cloud base image
    echo "Preparing Ubuntu disk image …"
    sudo cp "${ISO_DIR}/jammy-server-cloudimg-amd64.img" "${UBUNTU_DISK}"
    sudo qemu-img resize "${UBUNTU_DISK}" "${UBUNTU_DISK_GB}G"
    sudo chown libvirt-qemu:kvm "${UBUNTU_DISK}" 2>/dev/null || true

    # Inject the SSH public key into cloud-init user-data
    SSH_PUB_KEY_VAL="$(cat "${SSH_PUB_KEY}")"
    sed "s|__SSH_PUBLIC_KEY__|${SSH_PUB_KEY_VAL}|g" \
        "${SCRIPT_DIR}/cloud-init/ubuntu-user-data" > /tmp/ubuntu-user-data.tmp

    # Build cloud-init seed ISO (prefer cloud-localds, fall back to genisoimage)
    if command -v cloud-localds &>/dev/null; then
        cloud-localds "${UBUNTU_SEED}" /tmp/ubuntu-user-data.tmp \
            "${SCRIPT_DIR}/cloud-init/ubuntu-meta-data"
    else
        cp "${SCRIPT_DIR}/cloud-init/ubuntu-meta-data" /tmp/ubuntu-meta-data.tmp
        mkdir -p /tmp/cidata
        cp /tmp/ubuntu-user-data.tmp /tmp/cidata/user-data
        cp /tmp/ubuntu-meta-data.tmp /tmp/cidata/meta-data
        genisoimage -output "${UBUNTU_SEED}" -volid cidata \
            -joliet -rock /tmp/cidata/user-data /tmp/cidata/meta-data
    fi

    echo "Creating ubuntu-vm …"
    virt-install \
        --name ubuntu-vm \
        --memory "${UBUNTU_RAM_MB}" \
        --vcpus "${UBUNTU_VCPUS}" \
        --import \
        --disk "path=${UBUNTU_DISK},format=qcow2,bus=virtio" \
        --disk "path=${UBUNTU_SEED},device=cdrom,readonly=on" \
        --network "network=${LAB_NET_NAME},model=virtio,mac=${UBUNTU_MAC}" \
        --os-variant ubuntu22.04 \
        --graphics none \
        --serial pty \
        --console pty,target_type=serial \
        --noautoconsole
    echo "ubuntu-vm created."
    ensure_vm_running ubuntu-vm
fi

# ─────────────────────────────────────────────────────────────
# 2. FreeBSD VM — official QCOW2 + virt-customize
# ─────────────────────────────────────────────────────────────
echo
echo "── FreeBSD VM ─────────────────────────────────────────"

if vm_exists freebsd-vm; then
    echo "freebsd-vm already exists — ensuring it is running."
    ensure_vm_running freebsd-vm
else
    FREEBSD_SRC="${ISO_DIR}/FreeBSD-amd64.qcow2"
    FREEBSD_DISK="${VM_DISK_DIR}/freebsd-vm.qcow2"
    FREEBSD_SEED="/tmp/freebsd-seed.iso"

    echo "Preparing FreeBSD disk image …"
    sudo cp "${FREEBSD_SRC}" "${FREEBSD_DISK}"
    sudo qemu-img resize "${FREEBSD_DISK}" "${FREEBSD_DISK_GB}G"
    sudo chown libvirt-qemu:kvm "${FREEBSD_DISK}" 2>/dev/null || true

    # Inject SSH key and first-boot setup through cloud-init (NoCloud seed ISO)
    SSH_PUB_KEY_VAL="$(cat "${SSH_PUB_KEY}")"
    sed "s|__SSH_PUBLIC_KEY__|${SSH_PUB_KEY_VAL}|g" \
        "${SCRIPT_DIR}/cloud-init/freebsd-user-data" > /tmp/freebsd-user-data.tmp

    # Build cloud-init seed ISO (NoCloud)
    if command -v cloud-localds &>/dev/null; then
        cloud-localds "${FREEBSD_SEED}" /tmp/freebsd-user-data.tmp \
            "${SCRIPT_DIR}/cloud-init/freebsd-meta-data"
    else
        cp "${SCRIPT_DIR}/cloud-init/freebsd-meta-data" /tmp/freebsd-meta-data.tmp
        mkdir -p /tmp/freebsd-cidata
        cp /tmp/freebsd-user-data.tmp /tmp/freebsd-cidata/user-data
        cp /tmp/freebsd-meta-data.tmp /tmp/freebsd-cidata/meta-data
        genisoimage -output "${FREEBSD_SEED}" -volid cidata \
            -joliet -rock /tmp/freebsd-cidata/user-data /tmp/freebsd-cidata/meta-data
    fi

    echo "Creating freebsd-vm …"
    virt-install \
        --name freebsd-vm \
        --memory "${FREEBSD_RAM_MB}" \
        --vcpus "${FREEBSD_VCPUS}" \
        --import \
        --disk "path=${FREEBSD_DISK},format=qcow2,bus=virtio" \
        --disk "path=${FREEBSD_SEED},device=cdrom,readonly=on" \
        --network "network=${LAB_NET_NAME},model=virtio,mac=${FREEBSD_MAC}" \
        --os-variant freebsd14.0 \
        --graphics none \
        --serial pty \
        --noautoconsole
    echo "freebsd-vm created."
    ensure_vm_running freebsd-vm
fi

# ─────────────────────────────────────────────────────────────
# 3. Windows 10 VM — ISO + autounattend + virtio-win
# ─────────────────────────────────────────────────────────────
echo
echo "── Windows 10 VM ──────────────────────────────────────"

if vm_exists win10-vm; then
    echo "win10-vm already exists — ensuring it is running."
    ensure_vm_running win10-vm

elif [[ ! -f "${WIN10_ISO}" ]]; then
    echo "SKIP: Windows 10 ISO not found at ${WIN10_ISO}"
    echo "      Place the ISO there and re-run to create the Windows VM."

else
    WIN10_DISK="${VM_DISK_DIR}/win10-vm.qcow2"
    WIN10_DATA_ISO="${VM_DISK_DIR}/win10-data.iso"
    WIN10_DATA_ISO_TMP="/tmp/win10-data.iso"
    WIN10_ISO_LOCAL="${VM_DISK_DIR}/$(basename "${WIN10_ISO}")"
    VIRTIO_ISO_LOCAL="${VM_DISK_DIR}/virtio-win.iso"

    if [[ -f "${WIN10_DISK}" ]]; then
        echo "Windows disk already exists, reusing: ${WIN10_DISK}"
    else
        echo "Creating Windows disk image (${WIN10_DISK_GB}GB) …"
        sudo qemu-img create -f qcow2 "${WIN10_DISK}" "${WIN10_DISK_GB}G"
    fi
    sudo chown libvirt-qemu:kvm "${WIN10_DISK}" 2>/dev/null || true

    # Ensure installer media are accessible to libvirt-qemu (avoid /home permission issues)
    echo "Copying Windows installer media into ${VM_DISK_DIR} …"
    sudo cp -f "${WIN10_ISO}" "${WIN10_ISO_LOCAL}"
    sudo cp -f "${ISO_DIR}/virtio-win.iso" "${VIRTIO_ISO_LOCAL}"
    sudo chown libvirt-qemu:kvm "${WIN10_ISO_LOCAL}" "${VIRTIO_ISO_LOCAL}" 2>/dev/null || true

    # Build a small data ISO containing autounattend.xml + setup.ps1
    # Windows Setup scans all media for autounattend.xml automatically
    echo "Building autounattend data ISO …"
    DATADIR=$(mktemp -d)
    cp "${SCRIPT_DIR}/windows/autounattend.xml" "${DATADIR}/"
    cp "${SCRIPT_DIR}/windows/setup.ps1"        "${DATADIR}/"
    genisoimage -o "${WIN10_DATA_ISO_TMP}" -J -r -V "WINDATA" "${DATADIR}/"
    sudo mv -f "${WIN10_DATA_ISO_TMP}" "${WIN10_DATA_ISO}"
    sudo chown libvirt-qemu:kvm "${WIN10_DATA_ISO}" 2>/dev/null || true
    rm -rf "${DATADIR}"

    echo "Creating win10-vm …"
    virt-install \
        --name win10-vm \
        --memory "${WIN10_RAM_MB}" \
        --vcpus "${WIN10_VCPUS}" \
        --disk "path=${WIN10_DISK},format=qcow2,bus=virtio,cache=writeback" \
        --cdrom "${WIN10_ISO_LOCAL}" \
        --disk "path=${VIRTIO_ISO_LOCAL},device=cdrom,readonly=on" \
        --disk "path=${WIN10_DATA_ISO},device=cdrom,readonly=on" \
        --network "network=${LAB_NET_NAME},model=virtio,mac=${WIN10_MAC}" \
        --os-variant win10 \
        --graphics "vnc,listen=127.0.0.1,port=5910" \
        --video qxl \
        --noautoconsole
    echo "win10-vm created."
    echo "  VNC console available on localhost:5910 (use: virt-viewer win10-vm)"
    ensure_vm_running win10-vm
fi

echo
echo "VM status:"
virsh list --all | grep -E "ubuntu-vm|freebsd-vm|win10-vm" || true
