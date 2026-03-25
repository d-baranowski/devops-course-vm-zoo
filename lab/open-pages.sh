#!/usr/bin/env bash
# ============================================================
# open-pages.sh — Open browser tabs for VMs that are running,
#                 and the Windows 10 ISO download page when
#                 the ISO hasn't been placed yet.
#
# Usage:  bash open-pages.sh [--wait]
#   --wait   poll VM IPs until they respond before opening
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/config.sh"

WAIT=false
[[ "${1:-}" == "--wait" ]] && WAIT=true

# ── Helpers ───────────────────────────────────────────────────
open_url() {
    local url="$1"
    # Try common Linux desktop launchers in order
    if command -v xdg-open  &>/dev/null; then xdg-open  "$url" & return; fi
    if command -v gnome-open &>/dev/null; then gnome-open "$url" & return; fi
    if command -v kde-open   &>/dev/null; then kde-open   "$url" & return; fi
    if command -v sensible-browser &>/dev/null; then sensible-browser "$url" & return; fi
    echo "  (no browser launcher found — navigate to: $url)"
}

wait_for_http() {
    local host="$1" retries=30
    echo -n "  Waiting for http://${host} "
    for ((i=1; i<=retries; i++)); do
        if curl -sS --max-time 3 "http://${host}/" -o /dev/null 2>/dev/null; then
            echo " ✓"
            return 0
        fi
        echo -n "."
        sleep 5
    done
    echo " TIMEOUT"
    return 1
}

vm_running() {
    virsh domstate "$1" 2>/dev/null | grep -q "running"
}

# ── Windows 10 ISO ────────────────────────────────────────────
echo "═══════════════════════════════════════════════════"
echo "  vm-zoo — lab page launcher"
echo "═══════════════════════════════════════════════════"
echo

if [[ ! -f "${WIN10_ISO}" ]]; then
    echo "⚠  Windows 10 ISO not found."
    echo "   Expected: ${WIN10_ISO}"
    echo
    echo "   Opening Microsoft's Windows 10 ISO download page …"
    echo "   → https://www.microsoft.com/en-us/software-download/windows10ISO"
    echo
    echo "   Instructions:"
    echo "   1. Choose edition: Windows 10"
    echo "   2. Choose language: English (United States)"
    echo "   3. Download the 64-bit ISO"
    echo "   4. Save it as:  ${WIN10_ISO}"
    echo "   5. Re-run:      bash run-all.sh   (VMs already up will be skipped)"
    echo
    open_url "https://www.microsoft.com/en-us/software-download/windows10ISO"
else
    echo "✓ Windows 10 ISO present."
fi

# ── VM web pages ──────────────────────────────────────────────
echo "═══════════════════════════════════════════════════"
echo

declare -A VMS=(
    [ubuntu-vm]="${UBUNTU_IP}"
    [freebsd-vm]="${FREEBSD_IP}"
    [win10-vm]="${WIN10_IP}"
)
declare -A LABELS=(
    [ubuntu-vm]="🐧 Ubuntu"
    [freebsd-vm]="😈 FreeBSD"
    [win10-vm]="💻 Windows 10"
)

OPENED=0

for vmname in ubuntu-vm freebsd-vm win10-vm; do
    ip="${VMS[$vmname]}"
    label="${LABELS[$vmname]}"

    if ! virsh dominfo "${vmname}" &>/dev/null; then
        echo "  ${label}   — not yet created (run: bash run-all.sh)"
        continue
    fi

    if ! vm_running "${vmname}"; then
        echo "  ${label}   — VM exists but is not running"
        echo "              Start it with: virsh start ${vmname}"
        continue
    fi

    if [[ "${WAIT}" == true ]]; then
        wait_for_http "${ip}" || true
    fi

    if curl -sS --max-time 3 "http://${ip}/" -o /dev/null 2>/dev/null; then
        echo "  ${label}   → http://${ip}/ [opening]"
        open_url "http://${ip}/"
        OPENED=$((OPENED+1))
    else
        echo "  ${label}   → http://${ip}/ [web server not yet responding]"
        echo "              Try again in a moment, or run:  bash run-all.sh"
    fi
done

echo
if [[ $OPENED -gt 0 ]]; then
    echo "Opened ${OPENED} browser tab(s)."
else
    echo "No VM pages opened yet — run  bash run-all.sh  first."
fi
