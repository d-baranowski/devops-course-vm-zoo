#!/usr/bin/env bash
# ============================================================
# 01-create-network.sh — SSH key + libvirt network with fixed IPs
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

virsh_sys() {
    virsh -c "${LIBVIRT_DEFAULT_URI}" "$@"
}

net_is_active() {
    virsh_sys net-list --name | grep -Fxq "${LAB_NET_NAME}"
}

# ── SSH keypair ───────────────────────────────────────────────
mkdir -p "${KEY_DIR}"
chmod 700 "${KEY_DIR}"

if [[ ! -f "${SSH_KEY}" ]]; then
    echo "Generating SSH keypair → ${SSH_KEY}"
    ssh-keygen -t ed25519 -C "vm-zoo-lab" -f "${SSH_KEY}" -N ""
else
    echo "SSH key already exists: ${SSH_KEY}"
fi

# ── libvirt network ───────────────────────────────────────────
if virsh_sys net-info "${LAB_NET_NAME}" &>/dev/null; then
    echo "Network '${LAB_NET_NAME}' already defined — skipping."
else
    echo "Defining libvirt network '${LAB_NET_NAME}' …"
    virsh_sys net-define "${SCRIPT_DIR}/network/lab-net.xml"
fi

if net_is_active; then
    echo "Network '${LAB_NET_NAME}' is already active."
else
    if virsh_sys net-start "${LAB_NET_NAME}"; then
        echo "Network '${LAB_NET_NAME}' started."
    else
        # Race-safe fallback: if another process activated it, continue.
        if net_is_active; then
            echo "Network '${LAB_NET_NAME}' became active during startup attempt — continuing."
        else
            echo "ERROR: failed to start network '${LAB_NET_NAME}'."
            exit 1
        fi
    fi
fi

virsh_sys net-autostart "${LAB_NET_NAME}"

echo "Network '${LAB_NET_NAME}' is up."
virsh_sys net-info "${LAB_NET_NAME}"
