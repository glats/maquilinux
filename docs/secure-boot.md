# Maqui Linux Secure Boot Documentation

This document describes the Secure Boot implementation for Maqui Linux, including the shim review process, the signed package pattern, and the user enrollment path for the Maqui Secure Boot key.

## Overview

Maqui Linux supports Secure Boot through a chain of trust:

1. **shim** - First-stage UEFI bootloader, signed by Microsoft's UEFI CA (via shim-review)
2. **grub-efi-signed** - GRUB bootloader signed with Maqui Secure Boot key
3. **linux-signed** - Kernel signed with Maqui Secure Boot key
4. **MOK enrollment** - User enrolls Maqui Secure Boot key via `mokutil --import`

## Shim Review Process

The shim bootloader must be submitted to the [shim-review](https://github.com/rhboot/shim-review) project for Microsoft signing. This is an external process that requires:

1. Building shim UNSIGNED (this is what `shim.spec` produces)
2. Submitting the unsigned shim binaries to https://github.com/rhboot/shim-review
3. Waiting for Microsoft to sign the binaries
4. Receiving the signed shim binaries back

The `shim.spec` in this repository builds shim **UNSIGNED**. No signing operations are performed in the spec file or any build scripts.

### Submission Steps

1. Build shim: `mql build shim`
2. Extract the unsigned EFI binaries from the RPM:
   ```
   rpm2cpio shim-15.8-1.m264.x86_64.rpm | cpio -idmv
   ```
3. Submit `usr/lib/efi/shimx64.efi` and `usr/lib/efi/shimia32.efi` to shim-review
4. Follow the shim-review process at https://github.com/rhboot/shim-review

## Signed Package Pattern

Once shim is Microsoft-signed, Maqui Linux uses a `-signed` package pattern for the bootloader and kernel:

### linux-signed
- Built from the same source as `linux.spec`
- Kernel binaries (`vmlinuz-*`) are signed with the Maqui Secure Boot key using `sbsign`
- Built **only** by the signer role on the secure build machine (rog)
- Process: unpack unsigned linux RPM payload → sbsign kernel → repack as `linux-signed` RPM

### grub-efi-signed
- Built from the same source as `grub.spec` (or `grub-efi.spec`)
- GRUB EFI binaries (`grubx64.efi`, `grubia32.efi`) are signed with the Maqui Secure Boot key using `sbsign`
- Built **only** by the signer role on the secure build machine (rog)
- Process: unpack unsigned grub RPM payload → sbsign EFI binaries → repack as `grub-efi-signed` RPM

### Signing Ceremony

The Maqui Secure Boot key is created in a user-run ceremony on the secure build machine (rog). This ceremony:

1. Generates a new Secure Boot key pair (PK, KEK, db keys)
2. Stores the private keys securely (hardware security module or offline storage)
3. The public keys are used to verify signed artifacts
4. No key operations are performed in any build scripts or spec files in this repository

## User Enrollment Path (Until shim is Microsoft-signed)

Until the shim bootloader is signed by Microsoft's UEFI CA, Secure Boot support requires the user to manually enroll the Maqui Secure Boot key:

### Enrollment Steps

1. Boot the Maqui Linux live ISO with Secure Boot **disabled** in firmware
2. Install Maqui Linux normally
3. After installation, reboot into the installed system
4. Enroll the Maqui Secure Boot key:
   ```bash
   mokutil --import /etc/maqui/keys/maqui-secure-boot.der
   ```
5. Reboot and follow the MOK enrollment prompt in the shim UEFI interface
6. Enable Secure Boot in firmware

### Key Location

The Maqui Secure Boot public key (DER format) is installed at:
```
/etc/maqui/keys/maqui-secure-boot.der
```

This key is provided by the `maqui-secure-boot-keys` package (to be created separately).

## libdnf5 Plugin Actions

For the snapshot DNF plugin actions to work, libdnf5 must be rebuilt with the `WITH_PLUGIN_ACTIONS=ON` CMake option:

```bash
cmake -DWITH_PLUGIN_ACTIONS=ON ...
```

**Note**: The `libdnf5.spec` file is owned by another worker. If `SPECS/libdnf5.spec` exists in this repository, do NOT edit it. Instead, record the required flag here and in the build documentation.

## Verification

To verify Secure Boot is working:

```bash
# Check Secure Boot status
mokutil --sb-state

# List enrolled keys
mokutil --list-enrolled

# Verify kernel signature
sbverify --cert /etc/maqui/keys/maqui-secure-boot.der /boot/vmlinuz-*
```

## References

- [shim-review](https://github.com/rhboot/shim-review) - Microsoft shim signing process
- [sbsigntools](https://git.kernel.org/pub/scm/linux/kernel/git/jejb/sbsigntools.git) - UEFI binary signing
- [mokutil](https://github.com/lcp/mokutil) - Machine Owner Key management
- [UEFI Secure Boot](https://uefi.org/specs/UEFI/2.10/27_Secure_Boot.html) - UEFI specification