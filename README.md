# osvbng-dut

Ansible that turns a freshly installed Debian 13 machine into a test
node for [osvbng](https://github.com/veesix-networks/osvbng): the
kernel and NIC setup DPDK needs, SR-IOV virtual functions, Docker,
containerlab, KVM, and the GitHub Actions runners that run osvbng's
suites on it. The lab veesix ::networks runs is described in
`inventory/lab/`, and the same playbooks deploy a lab on anyone's
hardware.

## What a person does

Software cannot do these:

1. Turn on VT-d (or AMD-Vi) and SR-IOV in the firmware.
2. Install Debian 13 from the netinst image. At software selection,
   tick only "SSH server" and "standard system utilities".
3. Give it an address, a user with sudo, and the controller's SSH
   public key.
4. Fit the NICs and cable them as the inventory's `links` say.

Everything after that is a playbook run from the controller.

## Running it

```
make setup                      # ansible-core and ansible-lint in .venv
make discover                   # each node's NICs: PCI address, driver, NUMA node, VFs
make deploy                     # everything, idempotent; reboots a node when it must
make cabling                    # what each port sees by LLDP, against the inventory
make runners                    # register the GitHub runners (needs gh logged in)
```

A node is named in the inventory by an SSH alias. The controller's
`~/.ssh/config` maps the alias to the node's address and user, so the
inventory holds no address and no login:

```
Host node-a
  HostName 192.0.2.10
  User osvbng
```

Nothing secret is stored here. A runner's registration token is asked
from GitHub by the controller's `gh` at the moment the runner is
registered, and is not written anywhere.

## The inventory

`inventory/lab/hosts.yml` lists each node's NICs by PCI address, how
many virtual functions each port gets, which runners the node carries
and with which labels, and `links`, the cables between ports. Runners
are labelled by the NICs a node carries (`nic-x520`, `nic-cx5`,
`nic-x710`), so a suite asks for hardware, not for a machine.

A port whose PCI address is not known yet is left `null` and skipped;
`make discover` prints the addresses once the card is in.

## Limitations

- Debian 13 on x86-64 with an Intel IOMMU is what has been run. The
  `iommu` variable takes `amd_iommu=on` for AMD hosts, untested.
- A ConnectX card's SR-IOV setting lives in its firmware; changing it
  needs a reboot, which the play does.
- The runners are registered to repositories, never to an
  organisation.
