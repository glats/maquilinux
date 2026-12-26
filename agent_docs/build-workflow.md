# Build Workflow
<!-- stability: mostly-stable | last-reviewed: 2026-07-10 -->

The pipeline from spec file to installed RPM in the chroot. All builds happen
inside the overlay chroot, never on the host.

## Pipeline Steps

### 1. Write or update the spec

Create or edit `packages/<package>/<package>.spec`. Follow conventions in
`spec-conventions.md`.

### 2. Fetch sources

```bash
scripts/fetch-spec-sources.sh packages/<package>/<package>.spec
```

Check `packages/<package>/sources/` for the tarballs. Place local inputs there too.

### 3. Enter the overlay chroot

```bash
mql chroot
```

Mounts overlay and drops into shell. Workspace: `/mnt/workspace`, repo: `/mnt/repo`.

### 4. Pre-build backup

`mql build` verifies a snapshot of the writable overlay before building.
If the snapshot fails, the build does not start.
See [backup-flow.md](backup-flow.md).

### 5. Build the RPM

```bash
mql build <package>
```

For multiarch:

```bash
mql build <package> --both
```

Output lands in `RPMS/`. See [spec-conventions.md](spec-conventions.md).

### 6. Install the RPM

```bash
mql install <package>
```

Runs `dnf install` inside the chroot from `/mnt/repo`.

### 7. Verify the installation

Run acceptance tests to confirm the package is functional:

```bash
mql chroot --exec "rpm -q <package>"       # Package registered in RPM DB
mql chroot --exec "rpm -V <package>"       # Files intact, no tampering
mql chroot --exec "<binary> --version"     # Binary executes (exit 0)
mql chroot --exec "ldd /usr/lib/<lib>.so"  # Shared libs linked (if any)
```

See [acceptance-tests.md](acceptance-tests.md) for full test specification.

### Boot and TLS integration

The `udev` package owns `/etc/init.d/udev` and its `sysinit` runlevel link.
It starts the device daemon, triggers subsystem and device events, and waits
up to 30 seconds for processing before network services proceed. A trigger or
settle failure fails the service rather than claiming device readiness.

The `ca-certificates` payload owns `/etc/ssl/cert.pem`, linked to
`certs/ca-certificates.crt`. The existing `/etc/pki/tls/certs` compatibility
links remain available. The release package requires both device management
and CA data; its postinstall script does not recreate the CA-owned link.

Run `python3 -B -m unittest discover -s tests -p test_boot_packaging.py -v`
for focused packaging and service failure-path checks. These checks do not
build RPMs or certify an image. Qualify the exact resulting image with normal
OpenRC startup, automatic DHCP, DNS, certificate-verified HTTPS without curl
configuration files, and guest-requested poweroff. Do not replace these checks
with manual interface selection or disabled TLS verification.

### 8. Regenerate repo metadata

```bash
mql repo update
```

Rebuilds repo index so new packages are available as dependencies.

### 9. Post-build backup

`mql build` verifies another writable-layer snapshot after each build attempt,
even on failure. A failed snapshot fails the build command and keeps any RPMs
already produced; no backup is restored automatically.
See [backup-flow.md](backup-flow.md).

## Related Docs

- [Acceptance Tests](acceptance-tests.md) -- verification checks in detail
- [Backup Flow](backup-flow.md) -- backup lifecycle and restore
- [Spec Conventions](spec-conventions.md) -- how to write specs
- [Dependency Resolution](dependency-resolution.md) -- build order and deps
- [Chroot Lifecycle](chroot-lifecycle.md) -- overlay and mount management
- [Troubleshooting](troubleshooting.md) -- what to do when builds fail
