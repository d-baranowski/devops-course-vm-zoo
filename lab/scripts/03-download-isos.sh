#!/usr/bin/env bash
# ============================================================
# 03-download-isos.sh — Download OS images + virtio-win ISO
# NOTE: Windows 10 ISO must be placed manually (see config.sh)
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

mkdir -p "${ISO_DIR}"

discover_freebsd_url() {
    local base="https://download.freebsd.org/releases/VM-IMAGES/"
    local release latest_dir image_name

    release="$({ curl -fsSL "${base}" || true; } | \
        grep -Eo 'href="[0-9]+\.[0-9]+-RELEASE/"' | \
        sed -E 's/^href="([^"]+)\/$/\1/' | \
        sort -V | tail -n1)"

    if [[ -z "${release}" ]]; then
        return 1
    fi

    latest_dir="${base}${release}/amd64/Latest/"
    # Prefer cloud-init-ready image, then fall back to generic qcow2.
    image_name="$({ curl -fsSL "${latest_dir}" || true; } | \
        grep -Eo "FreeBSD-${release}-amd64-BASIC-CLOUDINIT-[a-z0-9]+\.qcow2\.xz" | head -n1)"

    if [[ -z "${image_name}" ]]; then
        image_name="$({ curl -fsSL "${latest_dir}" || true; } | \
            grep -Eo "FreeBSD-${release}-amd64\.qcow2\.xz" | head -n1)"
    fi

    if [[ -z "${image_name}" ]]; then
        return 1
    fi

    echo "${latest_dir}${image_name}"
}

download_if_missing() {
    local url="$1"
    local dest="$2"
    if [[ -f "${dest}" ]]; then
        echo "  Already exists: $(basename "${dest}")"
    else
        echo "  Downloading: $(basename "${dest}") …"
        wget --progress=bar:force -O "${dest}.tmp" "${url}"
        mv "${dest}.tmp" "${dest}"
    fi
}

# ── Ubuntu 22.04 cloud image ──────────────────────────────────
echo "[1/3] Ubuntu 22.04 cloud image"
download_if_missing \
    "${UBUNTU_IMAGE_URL}" \
    "${ISO_DIR}/jammy-server-cloudimg-amd64.img"

# ── FreeBSD 14.2 QCOW2 image (compressed) ────────────────────
echo "[2/3] FreeBSD VM image"
FREEBSD_XZ="${ISO_DIR}/FreeBSD-amd64.qcow2.xz"
FREEBSD_IMG="${ISO_DIR}/FreeBSD-amd64.qcow2"
if [[ ! -f "${FREEBSD_IMG}" ]]; then
    FREEBSD_URL="${FREEBSD_IMAGE_URL}"
    if ! curl -fsI "${FREEBSD_URL}" &>/dev/null; then
        echo "  Pinned FreeBSD URL is stale, discovering latest RELEASE image …"
        FREEBSD_URL="$(discover_freebsd_url)" || {
            echo "ERROR: failed to discover a valid FreeBSD RELEASE qcow2 image URL"
            exit 1
        }
        echo "  Using: ${FREEBSD_URL}"
    fi

    download_if_missing "${FREEBSD_URL}" "${FREEBSD_XZ}"
    echo "  Decompressing FreeBSD image …"
    xz --decompress --keep --force "${FREEBSD_XZ}"
else
    echo "  Already exists: FreeBSD-amd64.qcow2"
fi

# ── VirtIO drivers ISO (needed for Windows guest) ────────────
echo "[3/3] VirtIO Win drivers"
download_if_missing \
    "${VIRTIO_ISO_URL}" \
    "${ISO_DIR}/virtio-win.iso"

# ── Windows 10 ISO check ──────────────────────────────────────
echo
if [[ -f "${WIN10_ISO}" ]]; then
    echo "✓ Windows 10 ISO found: ${WIN10_ISO}"
else
    echo "⚠  Windows 10 ISO NOT found at: ${WIN10_ISO}"
    echo "   Download it manually from:"
    echo "   https://www.microsoft.com/en-us/software-download/windows10ISO"
    echo "   Save it as: ${WIN10_ISO}"
    echo "   (Windows VM creation will be skipped until this file exists)"
fi

echo
echo "Download step complete."
