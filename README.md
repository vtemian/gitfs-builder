# GitFS Ubuntu packages

This repository publishes [GitFS](https://github.com/vtemian/gitfs) for Ubuntu 22.04 (Jammy), 24.04 (Noble) and 26.04 (Resolute). The package installs the Rust executable in `/usr/bin/gitfs`. The package installs FUSE 3, Git and Git LFS. See [Git LFS setup](https://github.com/vtemian/gitfs/blob/v2.2.0/docs/usage.md#git-lfs) for tracking rules and write limits.

## Install

```sh
sudo apt update
sudo apt install software-properties-common
sudo add-apt-repository ppa:vladtemian/gitfs
sudo apt update
apt-cache policy gitfs
sudo apt install gitfs
gitfs --version
```

Check for a 3.0.0 or newer candidate to use indexed search on writable mounts. Alternatively, download the matching .deb and SHA256SUMS from [Releases](https://github.com/vtemian/gitfs-builder/releases). Verify with `sha256sum --check --ignore-missing SHA256SUMS` in the download directory and install with `sudo apt install ./gitfs_*.deb` with only the matching package present.

## Build and verify

Use a fresh Ubuntu environment matching the selected series with the universe component and updates enabled.

```sh
sudo apt-get update
sudo apt-get install build-essential debhelper devscripts fakeroot git ca-certificates \
  pkg-config libssl-dev zlib1g-dev xz-utils jq cargo-1.91 rustc-1.91
make build SERIES=noble
```

`make orig` fetches the exact commit from `VERSIONS`, checks its version and vendors the locked crates. CI shares one upstream tarball across the whole build. `make source` adds packaging metadata and creates an unsigned source upload. `make build` extracts that source package, builds with Cargo offline, runs the standard tests, then checks the .deb metadata and executable. Outputs go to `build/<series>/`. Run `make clean` before rebuilding the same series. Kernel-mounted tests run in the upstream GitFS repository.

## Publish

Update the version and full GitFS commit ID together in `VERSIONS`. Pull requests test all six series and architecture combinations using a disposable signing key and simulated uploads. They never use the Launchpad key or publish packages. A push to `master` whose commit title begins with `release:`, or a manual dispatch on `master`, publishes the amd64 and arm64 packages with checksums after all builds pass.

A separate job imports the Launchpad signing key from `PGP_KEY` and uses a single-line `GPG_PASSPHRASE` for batch signing. It verifies all source signatures before submitting to `ppa:vladtemian/gitfs`. Check [Launchpad](https://launchpad.net/~vladtemian/+archive/ubuntu/gitfs/+packages) for acceptance and final builds. A successful dput only confirms submission. A missing signing key fails the PPA job and leaves the GitHub downloads available.
