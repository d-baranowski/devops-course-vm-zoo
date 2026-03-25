#!/usr/bin/env bash
# ============================================================
# 05-provision-ansible.sh — Install Ansible collections + run playbook
# ============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${SCRIPT_DIR}/config.sh"

cd "${SCRIPT_DIR}/ansible"

echo "Installing Ansible collections …"
ansible-galaxy collection install -r requirements.yml --upgrade

echo "Waiting for VMs to be SSH-reachable …"
wait_for_ssh() {
    local host="$1" key="$2" user="$3"
    local retries="${SSH_WAIT_RETRIES:-12}"
    local interval="${SSH_WAIT_INTERVAL:-5}"
    echo -n "  ${host} "
    for ((i=1; i<=retries; i++)); do
        if ssh -o StrictHostKeyChecking=no \
               -o ConnectTimeout=5 \
               -o BatchMode=yes \
               -i "${key}" \
               "${user}@${host}" true 2>/dev/null; then
            echo " → reachable"
            return 0
        fi
        echo -n "."
        sleep "${interval}"
    done
    echo " → TIMEOUT (proceeding anyway)"
    return 1
}

wait_for_port() {
    local host="$1" port="$2"
    local retries="${WINRM_WAIT_RETRIES:-24}"
    local interval="${WINRM_WAIT_INTERVAL:-5}"
    echo -n "  ${host}:${port} "
    for ((i=1; i<=retries; i++)); do
        if timeout 1 bash -c "cat < /dev/null > /dev/tcp/${host}/${port}" 2>/dev/null; then
            echo " → reachable"
            return 0
        fi
        echo -n "."
        sleep "${interval}"
    done
    echo " → TIMEOUT (proceeding anyway)"
    return 1
}

LIMIT_HOSTS=()

if wait_for_ssh "${UBUNTU_IP}" "${SSH_KEY}" "${LAB_USER}"; then
    LIMIT_HOSTS+=(ubuntu)
else
    echo "WARN: Ubuntu not reachable over SSH, skipping ubuntu play."
fi

if [[ "${SKIP_FREEBSD_CHECK:-0}" == "1" ]]; then
    echo "SKIP_FREEBSD_CHECK=1 set, skipping FreeBSD reachability check."
else
    if wait_for_ssh "${FREEBSD_IP}" "${SSH_KEY}" "root"; then
        LIMIT_HOSTS+=(freebsd)
    else
        echo "WARN: FreeBSD not reachable over SSH, skipping freebsd play."
    fi
fi

echo "Waiting for Windows WinRM (5985) …"
if wait_for_port "${WIN10_IP}" 5985; then
    LIMIT_HOSTS+=(windows)
else
    echo "WARN: Windows WinRM not reachable, skipping windows play."
fi

if [[ ${#LIMIT_HOSTS[@]} -eq 0 ]]; then
    echo "No reachable targets for Ansible yet."
    echo "Retry later with: bash scripts/05-provision-ansible.sh"
    exit 0
fi

LIMIT_CSV="$(IFS=,; echo "${LIMIT_HOSTS[*]}")"
echo "Running Ansible against: ${LIMIT_CSV}"

echo
echo "Running Ansible playbook …"
ansible-playbook playbook.yml \
    -i inventory.ini \
    --limit "${LIMIT_CSV}" \
    --private-key "${SSH_KEY}" \
    -e "lab_password=${LAB_PASSWORD}" \
    ${1:+"$@"}

echo
echo "Provisioning complete."
