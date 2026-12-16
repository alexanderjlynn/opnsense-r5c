#!/bin/sh
# Assemble v0.1.6 on FreeBSD arm64 from the byte-exact v0.1.4 SD release.
set -eu

[ "$#" -eq 2 ] || {
    echo "Usage: sh $0 V0.1.4-IMAGE.img.gz NEW-OUTPUT-DIRECTORY" >&2
    exit 2
}
[ "$(uname -s):$(uname -p)" = FreeBSD:aarch64 ] && [ "$(id -u)" = 0 ] || {
    echo "Run as root on a FreeBSD arm64 builder." >&2
    exit 1
}
for tool in cc dtc fdtget fdtput "${R5C_PYTHON:-python3}"; do
    command -v "$tool" >/dev/null || { echo "$tool is required" >&2; exit 1; }
done

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
base=$1
expected=149907cbc993c2c2ff18f1d1e3eab0c82e0a96747e46b59b9806434518f57dc8
[ "$(sha256 -q "$base")" = "$expected" ] || {
    echo "Expected the official v0.1.4 RGE SD image. SHA-256 mismatch." >&2
    exit 1
}

mkdir "$2"
output=$(CDPATH= cd -- "$2" && pwd)
work=$(mktemp -d "$output/.r5c-build.XXXXXXXX")
root="$work/root"
image="$work/r5c.img"
asset=OPNsense-26.7.11p1-R5C-v0.1.6-RGE.img.gz
device=
mounted=no
cleanup()
{
    if [ "$mounted" = yes ]; then
        umount "$root" || return
    fi
    if [ -n "$device" ]; then
        mdconfig -d -u "$device" || return
    fi
    rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

echo "Expanding the v0.1.4 SD image."
gzip -dc "$base" > "$image"
# The immutable first 96 MiB contain the MBR, SPL, U-Boot and FAT partition.
dd if="$image" of="$work/boot-prefix" bs=1m count=96 status=none
mkdir "$root"
device=$(mdconfig -a -t vnode -f "$image")
mount "/dev/${device}s2a" "$root"
mounted=yes
sh "$here/prepare-root.sh" "$root"
umount "$root"
mounted=no
fsck_ufs -fn "/dev/${device}s2a"
mdconfig -d -u "$device"
device=

dd if="$image" of="$work/final-prefix" bs=1m count=96 status=none
cmp "$work/boot-prefix" "$work/final-prefix"
sh "$here/../arm64-opnsense-build/verify-r5c-dtb.sh" image "$image"
echo "Compressing the verified SD image."
gzip -n -3 -c "$image" > "$work/$asset"
gzip -t "$work/$asset"
checksum=$(sha256 -q "$work/$asset")
printf '%s  %s\n' "$checksum" "$asset" > "$work/$asset.sha256"
mv "$work/$asset" "$work/$asset.sha256" "$output/"
printf '%s\n' "$output/$asset"
