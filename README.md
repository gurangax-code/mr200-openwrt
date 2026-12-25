# Archer MR200 v1 — official OpenWrt build

This repository contains a small device overlay for the **TP-Link Archer MR200 v1**. It builds from the official OpenWrt source tree only.

## Upstream

- Source: https://github.com/openwrt/openwrt
- Release tag: `v25.12.7`
- Target: `ramips/mt7620`
- Device profile: `tplink_archer-mr200`
- Hardware: MT7620A, 16 MiB W25Q128 flash, 64 MiB RAM
- LTE modem: Huawei ME909s-120, USB NCM, serial AT port expected at `/dev/ttyUSB0`

No ImmortalWrt source, feeds, patches, or binaries are used.

## Flash layout overlay

The upstream v25.12.7 MR200 v1 DTS describes an 8 MiB flash. This overlay changes it to the previously specified 16 MiB layout:

| Region | Start | End (exclusive) | Size |
|---|---:|---:|---:|
| U-Boot | 0x000000 | 0x020000 | 128 KiB |
| Firmware | 0x020000 | 0xFC0000 | 15,872 KiB |
| Reserved | 0xFC0000 | 0xFD0000 | 64 KiB |
| ROM | 0xFD0000 | 0xFE0000 | 64 KiB |
| ROMFILE | 0xFE0000 | 0xFF0000 | 64 KiB |
| RADIO | 0xFF0000 | 0x1000000 | 64 KiB |

The image profile uses `16Mmtk` and a maximum firmware payload of 0xFA0000 bytes. The ROM, ROMFILE and RADIO partitions are marked read-only. U-Boot remains a separate read-only partition and is **not included in the sysupgrade image**.

**Important:** this layout must be checked against the actual 16 MiB flash dump and live `/proc/mtd` before flashing. Do not flash an image if the hardware dump does not confirm these offsets. This repository does not include or generate a U-Boot image.

## Build

On a Linux build host:

```sh
./build.sh
```

The script checks out the exact official OpenWrt tag, applies `patches/100-mr200-v1-16m.patch`, installs the package selection from `config.seed`, and builds only the MR200 sysupgrade image.

Output is under `openwrt/bin/targets/ramips/mt7620/`.

## Modem support

The image selects USB2/OHCI, CDC-NCM networking, RNDIS compatibility and the USB serial Option driver for the ME909s. NCM mode is expected; the modem must enumerate electrically before any serial/network driver can bind.

The upstream MR200 DTS already enables both EHCI and OHCI and exports `power_usb1`. This overlay does not change USB PHY reset or GPIO behavior without evidence from the board.

## Safety

- Use only a full verified backup of the original 16 MiB flash before changing partitions.
- Never write the U-Boot partition from this project.
- First test with a suitable initramfs/TFTP recovery path where available.
- A successful compile does not prove the image is safe to flash.
