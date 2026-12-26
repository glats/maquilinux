# Image boot services

Maqui Linux images (the rootfs tarball and the live ISO) enable a fixed set of
boot services declaratively, from a per-init config file, instead of relying on
RPM scriptlets. This keeps the image tooling independent of the init system and
fixes the missing udev/dhcpcd boot entries (E19) without touching package specs.

## The list

`images/services/openrc.list` declares the services an OpenRC image enables at
boot, one `<runlevel> <service>` pair per line:

```
sysinit udev
default dhcpcd
```

Blank lines and lines whose first non-blank character is `#` are ignored. Each
listed service must exist as `etc/init.d/<service>` in the image rootfs. It is
enabled by creating the relative symlink

```
etc/runlevels/<runlevel>/<service> -> ../../init.d/<service>
```

inside the image rootfs.

## Where it is applied

`lib/image-services.sh` provides the pure file-operation backend. Nothing there
runs chroot or rpm, so it is testable offline against a fake rootfs tree:

- `image_services_apply <rootfs> [init]` reads `images/services/<init>.list`
  (defaulting `<init>` to `${MQL_INIT:-openrc}`) and enables every listed
  service, dispatching to a backend `image_services_apply_<init>`.
- `image_services_verify <rootfs> [init]` (plus the `image_services_verify_openrc`
  backend) checks that every listed entry's init script and runlevel link are
  present and correct.

`lib/iso.sh`'s `mql_release_rootfs` runs `image_services_apply` on the rootfs
after the `dnf install` succeeds, so both the rootfs tarball and the ISO
(which are composed from that rootfs) carry the enabled services.
`scripts/provision-rootfs.sh` runs inside the chroot and verifies the same list
against `/` (overridable with `PROVISION_ROOTFS` for testing).

## Adding another init system

A fork that targets a different init system:

1. Adds `images/services/<init>.list` with its own runlevel/service pairs.
2. Adds an `image_services_apply_<init>` (and `image_services_verify_<init>`)
   backend function in `lib/image-services.sh`.
3. Sets `MQL_INIT=<init>` in `mql.conf` (or overrides it in `mql.local` / the
   environment, as with the other `MQL_*` keys).

## Relationship to package scriptlets

The `%maqui_service_*` macros in `packages/maquilinux-macros/sources/macros.maquilinux-service` cover
installs on live systems, where RPM scriptlets enable and disable services.
This list covers images, where the release tooling composes the rootfs directly
and no scriptlet runs at the right time.
