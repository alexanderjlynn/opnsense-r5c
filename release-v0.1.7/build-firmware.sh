#!/bin/sh
set -eu

[ "$#" -eq 1 ] || { echo "Usage: sh $0 NEW_FIRMWARE_OUTPUT_DIR" >&2; exit 2; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mkdir "$1"
output=$(CDPATH= cd -- "$1" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
cd "$work"

uboot=ece349ade2973e220f524ce59e59711cc919263f
rkbin=3e288fe814e059dd06833495f845cab04ac20a5c
bl31=rk3568_bl31_v1.46.elf
ddr=rk3566_ddr_1056MHz_v1.26.bin

curl -fLsS --retry 3 "https://codeload.github.com/u-boot/u-boot/tar.gz/$uboot" -o u-boot.tar.gz
for blob in "$bl31" "$ddr"; do
    curl -fLsS --retry 3 "https://raw.githubusercontent.com/rockchip-linux/rkbin/$rkbin/bin/rk35/$blob" -o "$blob"
done
sha256sum -c <<'SHA256'
c51a3c160ee8a7f4304e52498ecfe327789c9464a3681b5c5bd3c72b1f18a079  u-boot.tar.gz
c81ac7e8e1fd727cf7f0db62a9aaea760bde2b270e34d98eb264a264b86df749  rk3568_bl31_v1.46.elf
9966c21aadf00737ccecc2fad6fe3c902ff26956433029f70dfd759d4f60616a  rk3566_ddr_1056MHz_v1.26.bin
SHA256

tar -xzf u-boot.tar.gz
cd "u-boot-$uboot"
for patch in "$here"/patches/july-*.patch "$here"/patches/dec-*.patch "$here/patches/r5c-edid-budget.patch" "$here/patches/r5c-hdmi-diagnostics.patch"; do
    git apply "$patch"
done

export BL31="$work/$bl31"
export ROCKCHIP_TPL="$work/$ddr"
export SOURCE_DATE_EPOCH=1797422400
make nanopi-r5c-rk3568_defconfig
scripts/kconfig/merge_config.sh -m .config \
    "$here/../arm64-opnsense-build/u-boot-nanopi-r5c/files/sd_emmc_diagnostic_fragment" \
    "$here/console.config"
make olddefconfig
for option in VIDEO VIDEO_ROCKCHIP DISPLAY_ROCKCHIP_HDMI USB_KEYBOARD CONSOLE_MUX CONSOLE_RECORD FAT_WRITE USE_PREBOOT EFI_LOADER; do
    grep -Fx "CONFIG_$option=y" .config
done
grep -Fx '# CONFIG_VIDEO_REMOVE is not set' .config
grep -F 'R5CEFI.OK' .config
make -j"${R5C_JOBS:-6}"

tools/dumpimage -l u-boot.itb
install -m 0644 u-boot.itb "$output/u-boot.itb"
