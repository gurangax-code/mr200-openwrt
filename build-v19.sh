#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OPENWRT_DIR="$ROOT/openwrt-v19"
TAG="v19.07.10"

if [ ! -d "$OPENWRT_DIR/.git" ]; then
  git clone --branch "$TAG" --depth 1 https://github.com/openwrt/openwrt.git "$OPENWRT_DIR"
fi

cd "$OPENWRT_DIR"
git fetch --tags --depth 1 origin "$TAG"
git checkout --detach "$TAG"

# OpenWrt 19.07.10's TP-Link MTK image packer lacks a 16 MiB MTK layout.
# Add one matching this MR200's 16 MiB flash partition map.
python3 - <<'PY'
from pathlib import Path
p = Path("tools/firmware-utils/src/mktplinkfw2.c")
s = p.read_text()
needle = '\t\t/* terminating entry */'
entry = """\t\t{
\t\t\t.id\t\t= "16Mmtk",
\t\t\t.fw_max_len\t= 0xfa0000,
\t\t\t.kernel_la\t= 0x80000000,
\t\t\t.kernel_ep\t= 0x80000000,
\t\t\t.rootfs_ofs\t= 0x140000,
\t\t}, {
\t\t/* terminating entry */"""
if '"16Mmtk"' not in s:
    if needle not in s:
        raise SystemExit("Cannot locate mktplinkfw2 layout table terminator")
    s = s.replace(needle, entry, 1)
p.write_text(s)
PY

python3 - <<'PY'
from pathlib import Path
p = Path("target/linux/ramips/dts/ArcherMR200.dts")
s = p.read_text()
s = s.replace('reg = <0x20000 0x7b0000>;', 'reg = <0x20000 0xfa0000>;')
s = s.replace('rom: partition@7d0000 {\n\t\t\t\tlabel = "rom";\n\t\t\t\treg = <0x7d0000 0x10000>;', 'partition@fc0000 {\n\t\t\t\tlabel = "reserved";\n\t\t\t\treg = <0xfc0000 0x10000>;\n\t\t\t\tread-only;\n\t\t\t};\n\n\t\t\trom: partition@fd0000 {\n\t\t\t\tlabel = "rom";\n\t\t\t\treg = <0xfd0000 0x10000>;')
s = s.replace('partition@7e0000 {\n\t\t\t\tlabel = "romfile";\n\t\t\t\treg = <0x7e0000 0x10000>;', 'partition@fe0000 {\n\t\t\t\tlabel = "romfile";\n\t\t\t\treg = <0xfe0000 0x10000>;')
s = s.replace('radio: partition@7f0000 {\n\t\t\t\tlabel = "radio";\n\t\t\t\treg = <0x7f0000 0x10000>;', 'radio: partition@ff0000 {\n\t\t\t\tlabel = "radio";\n\t\t\t\treg = <0xff0000 0x10000>;')
if 'reg = <0x20000 0xfa0000>;' not in s or 'partition@fd0000' not in s or 'partition@fe0000' not in s or 'partition@ff0000' not in s:
    raise SystemExit("MR200 DTS partition transformation failed; refusing to build")
p.write_text(s)

p = Path("target/linux/ramips/image/mt7620.mk")
s = p.read_text()
old = '''define Device/ArcherMR200
  $(Device/Archer)
  DTS := ArcherMR200
  SUPPORTED_DEVICES := mr200
  TPLINK_FLASHLAYOUT := 8MLmtk
  TPLINK_HWID := 0xd7500001
  TPLINK_HWREV := 0x4a
  DEVICE_PACKAGES := kmod-mt76x0e kmod-usb2 kmod-usb-net kmod-usb-net-rndis kmod-usb-serial kmod-usb-serial-option adb-enablemodem
  DEVICE_TITLE := TP-Link ArcherMR200
endef'''
new = '''define Device/ArcherMR200
  $(Device/Archer)
  DTS := ArcherMR200
  SUPPORTED_DEVICES := mr200
  IMAGE_SIZE := 16000k
  TPLINK_FLASHLAYOUT := 16Mmtk
  TPLINK_HWID := 0xd7500001
  TPLINK_HWREV := 0x4a
  DEVICE_PACKAGES := kmod-mt76x0e kmod-usb2 kmod-usb-ohci kmod-usb-net kmod-usb-net-rndis kmod-usb-net-cdc-ncm kmod-usb-serial kmod-usb-serial-option usb-modeswitch
  DEVICE_TITLE := TP-Link ArcherMR200
endef'''
if old not in s:
    raise SystemExit("OpenWrt 19.07.10 ArcherMR200 profile not found; refusing to build")
p.write_text(s.replace(old, new))
PY

cp "$ROOT/config.v19.seed" .config
make defconfig
make -j"$(nproc)" download
make -j"$(nproc)" V=s

echo
echo "OpenWrt 19.07.10 build complete."
find bin/targets/ramips/mt7620 -maxdepth 1 -type f \( -name '*ArcherMR200*' -o -name '*mr200*' \)
