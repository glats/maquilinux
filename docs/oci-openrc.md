# OCI Base Image: OpenRC Flavor

This document describes the OCI base image produced by the Maqui Linux
release tooling. The image is a minimal root filesystem containing the
packages listed in `images/profiles/oci-openrc.list`, built from the
candidate repository.

## Image tag

The official image tag is `maqui:26.4-openrc`. The tag names the flavor:
OpenRC is the init system inside the container. Other init systems are
separate flavors that forks may add; the Maqui Linux team supports only
OpenRC.

## How it is produced

The command `mql release compose oci-openrc` composes the root filesystem
for the OCI base image from the candidate repository using the profile at
`images/profiles/oci-openrc.list`. The profile contains exactly these nine
entries, one per line:

```
filesystem
maquilinux
maquilinux-release
openrc
bash
coreutils
dnf5
rpm
ca-certificates
curl
```

The resulting root filesystem is a tar archive suitable for `docker import`
or equivalent OCI tooling. An evidence manifest is produced alongside the
artifact.

## Process contract

The container base image follows the contract defined in the Gas Town
campaign (`odd/gastown-campaign.md`):

- **oci-build-script**: A script that composes a minimal OCI image from the
  candidate repository, with a manifest and bats checks of its layout and
  config.
- **oci-publish-run**: A trusted build, run test, and registry push of the
  OCI base image.

Both items are proposed and not yet delivered. No OCI build or push script
exists in `scripts/` today.

## Publication

The official OCI registry is GHCR under the project's GitHub organization.
**The GHCR push is user-run only.** No agent, CI job, or automated process
has credentials or authority to push to the registry. The user runs the
publish step explicitly after reviewing the built artifact and its evidence
manifest.

## Current state

No container has been built or pushed. The profile, compose command, and
this document exist so that when the `oci-build-script` and `oci-publish-run`
items are implemented, the pipeline is defined and the tag is reserved.