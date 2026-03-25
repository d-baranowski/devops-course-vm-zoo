#!/usr/bin/env bash
# ============================================================
# 02-create-nfs.sh — Set up NFS share on the host
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

# Install NFS packages if required (fresh Ubuntu hosts may miss /usr/sbin/exportfs)
if ! command -v exportfs &>/dev/null; then
    echo "Installing NFS server packages …"
    sudo apt-get update
    sudo apt-get install -y nfs-kernel-server nfs-common
fi

if ! dpkg-query -W -f='${Status}' nfs-kernel-server 2>/dev/null | grep -q "install ok installed"; then
    echo "Installing nfs-kernel-server …"
    sudo apt-get update
    sudo apt-get install -y nfs-kernel-server nfs-common
fi

# Pin auxiliary NFS RPC ports so firewall rules are deterministic.
sudo mkdir -p /etc/nfs.conf.d
sudo tee /etc/nfs.conf.d/vm-zoo.conf >/dev/null <<'EOF'
[nfsd]
vers3 = y
vers4 = y

[mountd]
port = 20048

[statd]
port = 32765
outgoing-port = 32766

[lockd]
port = 32767
udp-port = 32767
EOF

# Create the shared directory
sudo mkdir -p "${NFS_EXPORT_DIR}"
sudo chmod 777 "${NFS_EXPORT_DIR}"

# Put a welcome file in the shared drive
echo "vm-zoo shared NFS drive — $(date)" | sudo tee "${NFS_EXPORT_DIR}/README.txt" > /dev/null

# Add export entry (idempotent)
EXPORT_LINE="${NFS_EXPORT_DIR} 192.168.100.0/24(rw,sync,no_root_squash,no_subtree_check)"
sudo touch /etc/exports
if ! sudo grep -qF "${NFS_EXPORT_DIR}" /etc/exports; then
    echo "${EXPORT_LINE}" | sudo tee -a /etc/exports
    echo "Added NFS export: ${EXPORT_LINE}"
else
    echo "NFS export already present."
fi

if command -v exportfs &>/dev/null; then
    sudo exportfs -ra
else
    sudo /usr/sbin/exportfs -ra
fi
sudo systemctl restart rpcbind || true
sudo systemctl restart nfs-kernel-server
sudo systemctl enable --now nfs-kernel-server

# If host firewall (UFW) is enabled, allow NFS/RPC from lab network.
if command -v ufw &>/dev/null; then
    UFW_STATUS=$(sudo ufw status | head -n1 || true)
    if echo "${UFW_STATUS}" | grep -qi "Status: active"; then
        echo "UFW is active: allowing NFS/RPC from 192.168.100.0/24 …"
        sudo ufw allow from 192.168.100.0/24 to any port 111 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 111 proto udp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 2049 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 2049 proto udp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 20048 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 20048 proto udp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32765 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32765 proto udp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32766 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32766 proto udp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32767 proto tcp >/dev/null || true
        sudo ufw allow from 192.168.100.0/24 to any port 32767 proto udp >/dev/null || true
    fi
fi

echo
echo "NFS share ready: ${NFS_EXPORT_DIR}"
if command -v exportfs &>/dev/null; then
    sudo exportfs -v | grep shared || true
else
    sudo /usr/sbin/exportfs -v | grep shared || true
fi
