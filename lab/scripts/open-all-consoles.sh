#!/usr/bin/env bash
set -euo pipefail

URI="qemu:///system"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=/dev/null
source "${LAB_DIR}/config.sh"

VMS=(ubuntu-vm freebsd-vm win10-vm)

if ! command -v virsh >/dev/null 2>&1; then
  echo "virsh is not installed"
  exit 1
fi

if ! command -v virt-viewer >/dev/null 2>&1; then
  echo "virt-viewer is not installed"
  echo "Install with: sudo apt install -y virt-viewer"
  exit 1
fi

find_terminal_emulator() {
  if command -v x-terminal-emulator >/dev/null 2>&1; then
    echo "x-terminal-emulator"
    return 0
  fi
  if command -v gnome-terminal >/dev/null 2>&1; then
    echo "gnome-terminal"
    return 0
  fi
  if command -v xfce4-terminal >/dev/null 2>&1; then
    echo "xfce4-terminal"
    return 0
  fi
  if command -v konsole >/dev/null 2>&1; then
    echo "konsole"
    return 0
  fi
  if command -v xterm >/dev/null 2>&1; then
    echo "xterm"
    return 0
  fi
  return 1
}

ensure_vm_running() {
  local vm="$1"

  if ! sg libvirt -c "virsh -c ${URI} dominfo ${vm}" >/dev/null 2>&1; then
    echo "Skipping ${vm}: VM not found in ${URI}"
    return 0
  fi

  local state
  state="$(sg libvirt -c "virsh -c ${URI} domstate ${vm}" | tr -d '\r')"
  if ! echo "${state}" | grep -qi running; then
    echo "Starting ${vm}..."
    sg libvirt -c "virsh -c ${URI} start ${vm}" >/dev/null
  fi
}

open_console() {
  local vm="$1"
  echo "Opening console for ${vm}..."

  # Launch in the background so this script can continue.
  nohup sg libvirt -c "virt-viewer --connect ${URI} ${vm}" >/dev/null 2>&1 &
}

open_ssh_terminal() {
  local title="$1"
  local ssh_user="$2"
  local ssh_host="$3"
  local terminal_bin="$4"

  local ssh_cmd
  ssh_cmd="ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i '${SSH_KEY}' ${ssh_user}@${ssh_host}; echo; echo 'SSH session ended. Press Enter to close.'; read -r"

  echo "Opening terminal for ${title} (${ssh_user}@${ssh_host})..."

  case "${terminal_bin}" in
    gnome-terminal)
      nohup gnome-terminal --title="${title}" -- bash -lc "${ssh_cmd}" >/dev/null 2>&1 &
      ;;
    xfce4-terminal)
      nohup xfce4-terminal --title="${title}" --command="bash -lc \"${ssh_cmd}\"" >/dev/null 2>&1 &
      ;;
    konsole)
      nohup konsole --new-tab -p tabtitle="${title}" -e bash -lc "${ssh_cmd}" >/dev/null 2>&1 &
      ;;
    *)
      nohup "${terminal_bin}" -T "${title}" -e bash -lc "${ssh_cmd}" >/dev/null 2>&1 &
      ;;
  esac
}

for vm in "${VMS[@]}"; do
  ensure_vm_running "${vm}"
done

TERMINAL_BIN=""
if TERMINAL_BIN="$(find_terminal_emulator)"; then
  open_ssh_terminal "Ubuntu VM" "${LAB_USER}" "${UBUNTU_IP}" "${TERMINAL_BIN}"
  sleep 0.3
  open_ssh_terminal "FreeBSD VM" "root" "${FREEBSD_IP}" "${TERMINAL_BIN}"
  sleep 0.3
else
  echo "No terminal emulator found (x-terminal-emulator/gnome-terminal/xfce4-terminal/konsole/xterm)."
  echo "Manual SSH commands:"
  echo "  ssh -i ${SSH_KEY} ${LAB_USER}@${UBUNTU_IP}"
  echo "  ssh -i ${SSH_KEY} root@${FREEBSD_IP}"
fi

open_console "win10-vm"

echo "Requested access windows for Ubuntu (SSH), FreeBSD (SSH), and Windows (GUI console)."
