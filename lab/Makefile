.PHONY: all check network nfs isos vms provision snapshots open clean win-console vm-ui vm-access

export LIBVIRT_DEFAULT_URI := qemu:///system

all: check network nfs isos vms provision

check:
	bash scripts/00-check-deps.sh

network:
	bash scripts/01-create-network.sh

nfs:
	bash scripts/02-create-nfs.sh

isos:
	bash scripts/03-download-isos.sh

vms:
	bash scripts/04-create-vms.sh

provision:
	bash scripts/05-provision-ansible.sh

snapshots:
	bash scripts/06-snapshots.sh

open:
	bash open-pages.sh

open-wait:
	bash open-pages.sh --wait

win-console:
	bash scripts/open-win-console.sh

vm-ui:
	bash scripts/open-all-consoles.sh

vm-access:
	bash scripts/open-all-consoles.sh

clean:
	@echo "WARNING: this destroys all VMs and removes the lab network."
	@read -r -p "Type 'yes' to confirm: " ans && [ "$$ans" = "yes" ]
	virsh destroy ubuntu-vm  || true
	virsh destroy freebsd-vm || true
	virsh destroy win10-vm   || true
	virsh undefine ubuntu-vm  --remove-all-storage || true
	virsh undefine freebsd-vm --remove-all-storage || true
	virsh undefine win10-vm   --remove-all-storage || true
	virsh net-destroy  lab-net || true
	virsh net-undefine lab-net || true
	sudo sed -i '\|/srv/shared|d' /etc/exports
	sudo exportfs -ra
	@echo "Clean complete."
