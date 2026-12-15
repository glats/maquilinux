Name:           linux
Version:        6.17.9
Release:        2.m264%{?dist}
Summary:        The Linux kernel

ExclusiveArch:  x86_64

%define debug_package        %{nil}
%define __debug_install_post %{nil}
%define __os_install_post    %{nil}

License:        GPL-2.0-only
URL:            https://www.kernel.org/
Source0:        https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-%{version}.tar.xz

BuildRequires:  gcc
BuildRequires:  make
BuildRequires:  bison
BuildRequires:  flex
BuildRequires:  perl

%description
The Linux kernel.

%prep
%autosetup -n linux-%{version}

%build
make mrproper
make defconfig

./scripts/config --file .config \
  --enable DEVTMPFS \
  --enable DEVTMPFS_MOUNT \
  --enable TMPFS \
  --enable EXT4_FS \
  --enable VIRTIO \
  --enable VIRTIO_PCI \
  --enable VIRTIO_BLK \
  --enable SCSI_VIRTIO \
  --enable VIRTIO_NET \
  --enable VIRTIO_CONSOLE \
  --enable VIRTIO_BALLOON \
  --enable ATA \
  --enable SATA_AHCI \
  --enable NET \
  --enable E1000 \
  --enable SERIAL_8250 \
  --enable SERIAL_8250_CONSOLE \
  --enable IA32_EMULATION \
  --enable OVERLAY_FS \
  --enable OVERLAY_FS_REDIRECT_DIR \
  --enable OVERLAY_FS_INDEX \
  --enable OVERLAY_FS_XINO_AUTO \
  --enable OVERLAY_FS_METACOPY \
  --enable SQUASHFS \
  --enable SQUASHFS_ZLIB \
  --enable SQUASHFS_LZ4 \
  --enable SQUASHFS_LZO \
  --enable SQUASHFS_XZ \
  --enable SQUASHFS_ZSTD \
  --enable SQUASHFS_EMBEDDED \
  --enable ISO9660_FS \
  --enable CDROM \
  --enable BLK_DEV_SR \
  --enable BLK_DEV_LOOP \
  --enable BLK_DEV_DM \
  --enable DM_BUFIO \
  --enable DM_SNAPSHOT \
  --enable DM_MIRROR \
  --enable EFI \
  --enable EFI_STUB \
  --enable EFI_PARTITION \
  --enable EFIVAR_FS \
  --enable BLK_DEV_NVME \
  --enable VFAT_FS \
  --enable FAT_DEFAULT_UTF8 \
  --enable NLS_CODEPAGE_437 \
  --enable NLS_ISO8859_1 \
  --enable NLS_UTF8 \
  --enable BTRFS_FS \
  --enable BTRFS_FS_POSIX_ACL \
  --enable DM_CRYPT \
  --enable CRYPTO_XTS \
  --enable CRYPTO_AES_NI_INTEL \
  --enable ZRAM \
  --enable ZRAM_BACKEND_ZSTD \
  --enable ZRAM_DEF_COMP_ZSTD \
  --enable USB_XHCI_HCD \
  --enable USB_STORAGE \
  --enable USB_UAS \
  --enable HID_GENERIC \
  --enable USB_HID \
  --enable DRM \
  --enable DRM_SIMPLEDRM \
  --enable SYSFB_SIMPLEFB \
  --enable DRM_FBDEV_EMULATION \
  --enable FRAMEBUFFER_CONSOLE \
  --module DRM_I915 \
  --module DRM_AMDGPU \
  --module DRM_NOUVEAU \
  --module DRM_VIRTIO_GPU \
  --module SND_HDA_INTEL \
  --module SND_HDA_CODEC_ANALOG \
  --module SND_HDA_CODEC_SIGMATEL \
  --module SND_HDA_CODEC_VIA \
  --module SND_HDA_CODEC_CONEXANT \
  --module SND_HDA_CODEC_SENARYTECH \
  --module SND_HDA_CODEC_CA0110 \
  --module SND_HDA_CODEC_CA0132 \
  --module SND_HDA_CODEC_CMEDIA \
  --module SND_HDA_CODEC_CM9825 \
  --module SND_HDA_CODEC_SI3054 \
  --module SND_HDA_GENERIC \
  --module SND_USB_AUDIO \
  --module CFG80211 \
  --module MAC80211 \
  --module IWLWIFI \
  --module IWLMVM \
  --module ATH10K \
  --module ATH10K_PCI \
  --module ATH11K \
  --module ATH11K_PCI \
  --module RTW88 \
  --module RTW88_8822BE \
  --module RTW88_8822CE \
  --module RTW88_8723DE \
  --module RTW88_8821CE \
  --module RTW88_8814AE \
  --module RTW88_PCI \
  --module RTW89 \
  --module RTW89_8851BE \
  --module RTW89_8852AE \
  --module RTW89_8852BE \
  --module RTW89_8852BTE \
  --module RTW89_8852CE \
  --module RTW89_8922AE \
  --module RTW89_PCI \
  --module MT7921E \
  --module BT \
  --module BT_HCIBTUSB \
  --module INPUT_EVDEV \
  --disable DEBUG_INFO

make olddefconfig

required_y=(
  DEVTMPFS
  DEVTMPFS_MOUNT
  TMPFS
  EXT4_FS
  VIRTIO
  VIRTIO_PCI
  VIRTIO_BLK
  SCSI_VIRTIO
  VIRTIO_NET
  VIRTIO_CONSOLE
  VIRTIO_BALLOON
  ATA
  SATA_AHCI
  NET
  E1000
  SERIAL_8250
  SERIAL_8250_CONSOLE
  IA32_EMULATION
  OVERLAY_FS
  OVERLAY_FS_REDIRECT_DIR
  OVERLAY_FS_INDEX
  OVERLAY_FS_XINO_AUTO
  OVERLAY_FS_METACOPY
  SQUASHFS
  SQUASHFS_ZLIB
  SQUASHFS_LZ4
  SQUASHFS_LZO
  SQUASHFS_XZ
  SQUASHFS_ZSTD
  SQUASHFS_EMBEDDED
  ISO9660_FS
  CDROM
  BLK_DEV_SR
  BLK_DEV_LOOP
  BLK_DEV_DM
  DM_BUFIO
  DM_SNAPSHOT
  DM_MIRROR
  EFI
  EFI_STUB
  EFI_PARTITION
  EFIVAR_FS
  BLK_DEV_NVME
  VFAT_FS
  FAT_DEFAULT_UTF8
  NLS_CODEPAGE_437
  NLS_ISO8859_1
  NLS_UTF8
  BTRFS_FS
  BTRFS_FS_POSIX_ACL
  DM_CRYPT
  CRYPTO_XTS
  CRYPTO_AES_NI_INTEL
  ZRAM
  ZRAM_BACKEND_ZSTD
  ZRAM_DEF_COMP_ZSTD
  USB_XHCI_HCD
  USB_STORAGE
  USB_UAS
  HID_GENERIC
  USB_HID
  DRM
  DRM_SIMPLEDRM
  SYSFB_SIMPLEFB
  DRM_FBDEV_EMULATION
  FRAMEBUFFER_CONSOLE
)
for s in "${required_y[@]}"; do
  grep -q "^CONFIG_${s}=y" .config || { echo "missing CONFIG_$s"; exit 1; }
done

required_m=(
  DRM_I915
  DRM_AMDGPU
  DRM_NOUVEAU
  DRM_VIRTIO_GPU
  SND_HDA_INTEL
  SND_HDA_CODEC_ANALOG
  SND_HDA_CODEC_SIGMATEL
  SND_HDA_CODEC_VIA
  SND_HDA_CODEC_CONEXANT
  SND_HDA_CODEC_SENARYTECH
  SND_HDA_CODEC_CA0110
  SND_HDA_CODEC_CA0132
  SND_HDA_CODEC_CMEDIA
  SND_HDA_CODEC_CM9825
  SND_HDA_CODEC_SI3054
  SND_HDA_GENERIC
  SND_USB_AUDIO
  CFG80211
  MAC80211
  IWLWIFI
  ATH10K_PCI
  ATH11K_PCI
  RTW88_PCI
  RTW89_PCI
  MT7921E
  BT
  BT_HCIBTUSB
  INPUT_EVDEV
)
for s in "${required_m[@]}"; do
  grep -q "^CONFIG_${s}=m" .config || { echo "missing CONFIG_$s=m"; exit 1; }
done

make %{?_smp_mflags}

%check
:

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}

krel="$(make -s kernelrelease)"

make modules_install INSTALL_MOD_PATH=%{buildroot}/usr

if [ -L %{buildroot}/usr/lib/modules/${krel}/build ]; then
  rm -f %{buildroot}/usr/lib/modules/${krel}/build
fi
if [ -L %{buildroot}/usr/lib/modules/${krel}/source ]; then
  rm -f %{buildroot}/usr/lib/modules/${krel}/source
fi

install -d %{buildroot}/boot
install -m 0644 arch/x86/boot/bzImage %{buildroot}/boot/vmlinuz-${krel}
install -m 0644 System.map %{buildroot}/boot/System.map-${krel}
install -m 0644 .config %{buildroot}/boot/config-${krel}

cd %{buildroot}
find . \( -type f -o -type l \) -print | \
  sed 's|^\./|/|' | \
  while IFS= read -r p; do \
    case "$p" in \
      *[[:space:]]*) printf '"%s"\n' "$p" ;; \
      *)             printf '%s\n' "$p" ;; \
    esac; \
  done > %{builddir}/linux-files.list

test -s %{builddir}/linux-files.list

%posttrans
if [ -f /etc/maqui-installed ]; then
  for d in /usr/lib/modules/*/; do
    [ -d "$d" ] || continue
    k="$(basename "$d")"
    [ -f /boot/initramfs-$k.img ] || dracut --force --hostonly --kver "$k" /boot/initramfs-$k.img
  done
  [ -f /boot/grub/grub.cfg ] && grub-mkconfig -o /boot/grub/grub.cfg
fi
:

%postun
[ -f /boot/grub/grub.cfg ] && grub-mkconfig -o /boot/grub/grub.cfg
:

%files -f %{builddir}/linux-files.list
%defattr(-,root,root)

%changelog
* Sat Dec 12 2026 Maqui Linux <info@maquilinux.org> - 6.17.9-2.m264
- Enable EFI, NVMe, FAT, Btrfs, dm-crypt, zram, USB and simple framebuffer
  support, and fail the build when a required option is not built in.
- Enable BLK_DEV_LOOP; the former LOOP name is not a kernel symbol.
- Regenerate missing initramfs images and grub.cfg on installed systems.

* Tue Dec 23 2025 Juan Cuzmar <juan.cuzmar.s@gmail.com> - 6.17.9-1.m264
- Initial packaging of the Linux kernel for Maquilinux.
