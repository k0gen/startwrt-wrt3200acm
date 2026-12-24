<div align="center">
  <img src="docs/assets/logo.png" alt="StartWRT on Linksys logo" width="21%" />
  <h1 style="margin-top: 0;">StartWRT on Linksys WRT3200ACM</h1>
</div>

Unofficial StartWRT images for the Linksys WRT3200ACM. Download the latest
release from
[GitHub Releases](https://github.com/k0gen/startwrt-wrt3200acm/releases),
flash the sysupgrade or factory image, then finish setup at
`http://router.lan/`.

This is not a Start9 release. StartWRT remains Start9's software. The board is
not on Start9's supported list.

## Install

Most people should use a release image. The WRT3200ACM NAND overlay is too
small for a later `apk add` of the StartWRT binary, so the supported path is
the image with StartWRT already baked in.

1. Download the latest release assets and `sha256sums` from
   [GitHub Releases](https://github.com/k0gen/startwrt-wrt3200acm/releases).
2. Follow [docs/install.md](docs/install.md).

Board facts, dual-boot slots, and the overlay patch series are in
[docs/hardware.md](docs/hardware.md).

## Build

To rebuild the same image from the pinned StartWRT commit and this overlay:

```
make image
```

See [docs/build.md](docs/build.md).

## What this repository is

`main` is the only branch. It holds the install guide, the small patch series
required for this board, and the build that produces the release images.
Users do not need a special branch.

The overlay currently carries:

- 32-bit ARM compile fixes in `start-core`
- a Wi-Fi change that leaves a radio without `AP/VLAN` on the Admin password
- a first-boot script, because Image Builder installs packages without their
  maintainer scripts

When upstream accepts one of those changes, the matching patch leaves the
series.

## Contributions

Contributions are welcome. Open a pull request, help with testing on a
WRT3200ACM, or step in to co-maintain this port.
