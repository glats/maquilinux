---
title: "Get started"
description: "Download Maqui Linux, check the image and start it in QEMU."
---

You need a Linux computer with QEMU, KVM and 4 GB of free memory. The live system runs from memory and does not change your computer.

## Download and check the image

```sh
curl -LO https://download.maquilinux.org/iso/history/maquilinux-26.4-live-mate-x86_64.iso
curl -LO https://download.maquilinux.org/iso/history/maquilinux-26.4-live-mate-x86_64.iso.sha256
sha256sum -c maquilinux-26.4-live-mate-x86_64.iso.sha256
```

The last command must end in `OK`. If it does not, download the image again.

## Start it in QEMU

```sh
qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 4G \
  -vga virtio -serial stdio \
  -cdrom maquilinux-26.4-live-mate-x86_64.iso
```

The MATE desktop opens by itself in about a minute. Keep `-vga virtio`: this release has no driver for the default QEMU graphics card, and the screen stays black without it.

## Install a package

The terminal where you started QEMU is also a root console of the virtual machine. When the `bash` prompt appears there, install something with DNF:

```sh
dnf install tree
```

DNF asks you to accept the Maqui signing keys the first time. Changes are lost when you close the virtual machine.
