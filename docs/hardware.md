# Linksys WRT3200ACM hardware

This overlay targets one OpenWrt board. The facts below are the ones the
install and build guides assume.

## Board

| Item | Value |
| --- | --- |
| Board | Linksys WRT3200ACM (Rango) |
| OpenWrt profile | `linksys_wrt3200acm` |
| Target | `mvebu/cortexa9` |
| Package arch | `arm_cortex-a9_vfpv3-d16` |
| Ethernet | DSA `lan1` `lan2` `lan3` `lan4` and `wan` |
| Wi-Fi | `kmod-mwlwifi` (`mwlwifi-firmware-88w8964`) and `mwifiex` |
| Firmware slots | `kernel1`/`rootfs1` and `kernel2`/`rootfs2` |

`apk --print-arch` prints `armv7` on this board. The package label is
`arm_cortex-a9_vfpv3-d16`.

Sysupgrade writes the inactive firmware slot and flips `boot_part`. Keep a
serial console or the other slot bootable until the new image is confirmed.

## Why the image is baked

The NAND overlay is too small for a later `apk add` of the StartWRT binary.
That binary is about 46 MiB. The supported path is a release image with
StartWRT already installed, updated by flashing a newer sysupgrade from this
repository.

Do not add `/rom/usr/sbin/startwrt-serial`. StartWRT treats that file as the
official K1 firmware image. Setup mode, registry OTA, eMMC flash, and factory
reset assume that layout.

## Wi-Fi

The third radio (`mwifiex`) does not advertise `AP/VLAN`. Profile passwords
other than Admin stay on the two `mwlwifi` radios. The third radio keeps the
Admin password and stays up.

## Overlay delta

This repository stays close to the pinned StartWRT tree. It vendors neither
the monorepo nor a board-specific StartWRT fork. The current series is:

- 32-bit ARM compile fixes in `start-core`
- a Wi-Fi change that skips AP/VLAN setup on a phy that does not list
  `AP/VLAN`
- a first-boot script, because Image Builder installs packages without their
  maintainer scripts

When a StartWRT release already contains one of those changes, the matching
patch leaves `patches/series`.
