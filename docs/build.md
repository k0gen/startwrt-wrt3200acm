# Build the WRT3200ACM image

`main` is enough. There is no extra branch to check out.

## Requirements

- Docker
- Node.js 24 and npm, for the StartWRT web UI
- `make`, `git`, `curl`, `patch`, `python3`
- About 20 GB of disk for the fetched StartWRT tree, `node_modules`, SDK, and
  Image Builder

The Rust binary is cross-built in the pinned `cargo-zigbuild` container. The
OpenWrt SDK and Image Builder extract into Docker volumes and run in a local
`linux/amd64` container, including on a case-insensitive macOS filesystem.
When the Docker daemon cannot see the job paths, the build copies those inputs
into volumes. When the daemon has less than 12 GiB of RAM, the build enables
an 8 GiB swap file on that daemon host so `start-core` can finish compiling.
The OpenWrt SDK and Image Builder containers raise the file-descriptor limit
and disable the default Docker seccomp profile so `fakeroot` 1.37 can start.
Forgejo builds the apk and the firmware image in separate jobs, because a cold
armv7 rebuild already uses most of the runner's three-hour job limit.

## Build

```
git clone <this-repo>
cd startwrt-wrt3200acm
make image
```

`make image`:

1. Reads [upstream.lock](../upstream.lock)
2. Fetches the pinned StartWRT commit into `work/src`
3. Applies `patches/series`
4. Builds the production web UI and the armv7 `startwrt` binary
5. Packages `startwrt` for `arm_cortex-a9_vfpv3-d16`
6. Runs Image Builder for `linksys_wrt3200acm` with the first-boot overlay

Outputs land in `results/`:

- `openwrt-25.12.6-startwrt-<version>-mvebu-cortexa9-linksys_wrt3200acm-squashfs-sysupgrade.bin`
- `openwrt-25.12.6-startwrt-<version>-mvebu-cortexa9-linksys_wrt3200acm-squashfs-factory.img`
- `sha256sums`

## Refresh onto a new StartWRT tag

1. Set `STARTWRT_TAG` and `STARTWRT_COMMIT` in `upstream.lock`.
2. Run `make apply`. If a patch fails, refresh that patch against the new
   tree and retry.
3. Run `make image`.

Do not vendor the StartWRT monorepo in this repository. The lockfile and the
patch series are the fork.

## Check a patch series without building

```
make fetch
make apply
```
