---
title: "Primeros pasos"
description: "Descarga Maqui Linux, verifica la imagen y ejecútala en QEMU."
---

Necesitas un computador con Linux, QEMU, KVM y 4 GB de memoria libre. El sistema live corre en memoria y no modifica tu computador.

## Descarga y verifica la imagen

```sh
curl -LO https://download.maquilinux.org/iso/history/maquilinux-26.4-live-mate-x86_64.iso
curl -LO https://download.maquilinux.org/iso/history/maquilinux-26.4-live-mate-x86_64.iso.sha256
sha256sum -c maquilinux-26.4-live-mate-x86_64.iso.sha256
```

El último comando debe terminar en `OK`. Si no es así, descarga la imagen de nuevo.

## Ejecútala en QEMU

```sh
qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 4G \
  -vga virtio -serial stdio \
  -cdrom maquilinux-26.4-live-mate-x86_64.iso
```

El escritorio MATE se abre solo en cerca de un minuto. No quites `-vga virtio`: esta versión no incluye el controlador de la tarjeta gráfica predeterminada de QEMU y sin esa opción la pantalla queda en negro.

## Instala un paquete

La terminal desde la que abriste QEMU también es una consola root de la máquina virtual. Cuando aparezca ahí el prompt de `bash`, instala algo con DNF:

```sh
dnf install tree
```

La primera vez, DNF te pide aceptar las claves de firma de Maqui. Los cambios se pierden al cerrar la máquina virtual.
