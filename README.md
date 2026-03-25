# VM Zoo

Three VMs on one Ubuntu host, automated with KVM/libvirt scripts:

- Ubuntu Server (nginx) - 192.168.100.10
- FreeBSD (nginx) - 192.168.100.11
- Windows 10 (IIS) - 192.168.100.12

All VMs share:

- one private libvirt network: 192.168.100.0/24
- one NFS share from host: /srv/shared -> /mnt/shared in guests

## Final provisioning model

- Ubuntu: cloud-init
- FreeBSD: cloud-init (BASIC-CLOUDINIT image + seed ISO)
- Windows: autounattend.xml + first-boot PowerShell

## Prerequisites (host)

```bash
sudo apt update && sudo apt install -y \
  qemu-kvm libvirt-daemon-system libvirt-clients virtinst \
  libguestfs-tools cloud-image-utils genisoimage wget curl ansible virt-viewer

sudo usermod -aG libvirt,kvm $USER
newgrp libvirt
sudo systemctl enable --now libvirtd
```

Important:

- Use commands through libvirt system context.
- If your shell loses group context, run with: sg libvirt -c '<command>'

## Fresh install (recommended path)

1. Place Windows ISO manually:

```bash
cd lab
# put ISO at:
# lab/isos/Win10_22H2_English_x64.iso
```

2. Run full build:

```bash
sg libvirt -c 'bash run-all.sh'
# or
sg libvirt -c 'make all'
```

3. Open VM pages / helper page:

```bash
bash open-pages.sh
```

## Windows setup progress (required manual check)

Windows can take time at "Getting things ready". This is expected.

Use the dedicated console helper:

```bash
cd lab
bash scripts/open-win-console.sh
# or
make win-console
```

What this helper does:

- connects to qemu:///system
- starts win10-vm if it is stopped
- opens virt-viewer correctly

This avoids the common "no running virtual machine found" error from wrong URI/context.

### What to do while Windows is installing

- Keep the console open and wait for first boot/login automation.
- Do not delete/recreate VM unless it is truly stuck for a long time.

### Readiness checks from host

```bash
# IIS
curl -I http://192.168.100.12

# WinRM
timeout 2 bash -lc 'cat < /dev/null > /dev/tcp/192.168.100.12/5985' && echo winrm-open || echo winrm-closed
```

When WinRM opens, run provisioning again:

```bash
sg libvirt -c 'make provision'
```

## FreeBSD notes

FreeBSD is now created from cloud-init-capable image and seeded automatically.

If you need to rebuild only FreeBSD (without touching Ubuntu/Windows):

```bash
cd lab
sg libvirt -c 'bash scripts/07-rebuild-freebsd.sh'
```

Expected SSH access:

```bash
ssh -i lab/keys/lab_rsa root@192.168.100.11
```

## Key commands

```bash
cd lab
make check
make network
make nfs
make isos
make vms
make provision
make snapshots
make open
make open-wait
make win-console
make clean
```

## Project layout

```text
lab/
├── config.sh
├── run-all.sh
├── open-pages.sh
├── Makefile
├── scripts/
│   ├── 00-check-deps.sh
│   ├── 01-create-network.sh
│   ├── 02-create-nfs.sh
│   ├── 03-download-isos.sh
│   ├── 04-create-vms.sh
│   ├── 05-provision-ansible.sh
│   ├── 06-snapshots.sh
│   ├── 07-rebuild-freebsd.sh
│   └── open-win-console.sh
├── cloud-init/
│   ├── ubuntu-user-data
│   ├── ubuntu-meta-data
│   ├── freebsd-user-data
│   └── freebsd-meta-data
├── windows/
│   ├── autounattend.xml
│   └── setup.ps1
├── freebsd/
│   └── manual-setup.sh
└── ansible/
    ├── inventory.ini
    ├── playbook.yml
    ├── requirements.yml
    └── group_vars/
        ├── ubuntu.yml
        ├── freebsd.yml
        └── windows.yml
```

## Troubleshooting quick hits

- If libvirt looks "stopped": socket activation is normal; verify access with:

```bash
sg libvirt -c 'virsh -c qemu:///system list --all'
```

- If make all fails from group permissions:

```bash
sg libvirt -c 'make all'
```

- If Windows VM exists but is off: rerun VM step (it now auto-starts existing VMs):

```bash
sg libvirt -c 'make vms'
```
