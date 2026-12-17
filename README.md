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

On an install with nothing ticked at software selection (no SSH
server, no sudo, no ifupdown), step 3 on the console as root is:

```
cat > /etc/systemd/network/10-mgmt.network <<'EOF'
[Match]
Name=eno5

[Network]
Address=192.0.2.10/24
Gateway=192.0.2.1
DNS=192.0.2.1
EOF
systemctl enable --now systemd-networkd
echo "deb http://deb.debian.org/debian trixie main" > /etc/apt/sources.list
apt update
apt install -y openssh-server sudo
/usr/sbin/usermod -aG sudo osvbng
echo "osvbng ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/osvbng
```

with the port that `networkctl` shows as `degraded` in place of
`eno5`, then `ssh-copy-id` from the controller. `enable`, not only
`restart`: the playbook reboots the node once, and a networkd started
but not enabled comes back with no address.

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

`/srv` holds Docker, libvirt images and the runners' work. Without
`data_disks` it is a directory on the system disk, as on the lab's
nodes. `data_disks`, by `/dev/disk/by-id` name, are wiped once and
striped into one LVM volume at `/srv` instead. The disk holding `/` is
refused. A stripe is lost with any one disk; nothing on it is kept.

A port's far end is on another node, so a suite drives that node
too. Each node's runner user and login user get an SSH key made on
the node, authorised for the same user on the node at the other end
of its `links`, which `ssh peer` reaches. Only the public half leaves
the node. A node cabled to more than one other node is refused, since
`peer` would not say which.

## Limitations

- Debian 13 on x86-64 with an Intel IOMMU is what has been run. The
  `iommu` variable takes `amd_iommu=on` for AMD hosts, untested.
- A ConnectX card's SR-IOV setting lives in its firmware; changing it
  needs a reboot, which the play does. A retail X710 in an HPE server
  also needs Virtualization Mode set to SR-IOV in the card's own page
  of System Utilities, which no software here can reach.
- Each lab node runs from one consumer 960 GB SATA SSD (Kingston
  A400) without DRAM or power-loss protection. Measured with fio on
  osvbng-dut-1, 2026-12-17: about 1.5 GB of a long write lands at
  290 MB/s, after which writes run at 4 to 30 MB/s until the drive
  has been idle; 4 KiB synced writes about 300 a second. Reads are
  490 MB/s. Functional suites do not notice; a setup-rate figure from
  these nodes may be the disk's, and a datacenter SSD with power-loss
  protection is the fix if a scale run shows the CP's journal waiting
  on fsync.
- The runners are registered to repositories, never to an
  organisation.
- A runner with the label `vbng-ci` is the PR gate's and runs under
  `ghgate`, a user with no sudo and no group: once a maintainer
  approves its run, a pull request from a fork is a stranger's code on
  the node. The lab's runners, which need sudo and docker, are
  `ghrunner`'s. A job that holds a write token or a secret and needs
  no lab names `vbng-trusted`, a runner of `ghrunner`'s that no pull
  request's code runs on.
