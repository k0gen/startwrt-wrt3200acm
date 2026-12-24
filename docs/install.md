# Install StartWRT on Linksys WRT3200ACM

Use a release image from
[GitHub Releases](https://github.com/k0gen/startwrt-wrt3200acm/releases).
Do not install the official Start9 K1 firmware, and do not add
`/rom/usr/sbin/startwrt-serial`.

The images are unsigned community builds. Check `sha256sums` before flashing.

## Before you start

- A Linksys WRT3200ACM
- Ethernet to a LAN port
- The router currently running stock Linksys firmware, or OpenWrt 25.12.7
- A saved backup of the current configuration if the router is already in use

Keep a serial console or the other firmware slot bootable until the new image
is confirmed. WRT3200ACM sysupgrade writes the inactive slot and flips
`boot_part`.

## From stock Linksys firmware

Flash the factory image with OpenWrt's WRT3200ACM instructions:

https://openwrt.org/toh/linksys/wrt3200acm

Use this repository's `*-squashfs-factory.img`, not a Start9 K1 image.

## From OpenWrt already on the router

Copy the sysupgrade image and write it. A clean flash resets settings:

```
scp -O openwrt-25.12.7-startwrt-*-linksys_wrt3200acm-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/sysupgrade.bin
ssh root@192.168.1.1 'sysupgrade -n /tmp/sysupgrade.bin'
```

`-O` makes `scp` use the protocol OpenWrt's SSH server supports. After a clean
flash the LAN address is `192.168.1.1` and root has no password.

A settings-preserving `sysupgrade` without `-n` keeps the current LAN address
and overlay mounts. Use that only when you already know the current config.

## First boot

1. Connect to the LAN.
2. Open `http://router.lan/`. If the name does not resolve, use the LAN IP.
3. Create the root password when asked. It is the SSH, LuCI, and StartWRT
   password.
4. Review the adopt screen and confirm. Until you confirm, StartWRT stays in
   guest mode and LuCI remains available on the LAN IP.

After adopt, StartWRT answers on the LAN IP and on `router.lan`. LuCI stays
available at `/luci`.

## Wi-Fi

Enable Wi-Fi from the StartWRT UI after adopt. The third radio on this board
(`mwifiex`) does not support `AP/VLAN`. Profile passwords other than Admin
stay on the two `mwlwifi` radios. The third radio keeps the Admin password
and stays up.

## Updates

This image does not use StartWRT registry OTA. Flash a newer sysupgrade from
this repository. Keep settings unless the release notes say otherwise.

## Uninstall

Flash official OpenWrt 25.12.7 for `linksys_wrt3200acm`. That replaces the
firmware slot. A package-only removal is not the supported path on this NAND.
