#!/bin/sh
set -eu

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

[ "$#" -eq 2 ] || die "usage: $0 V0.1.4-IMAGE.img.gz OUTPUT_DIRECTORY"
[ "$(uname -s)" = Darwin ] || die "this builder requires macOS"
command -v docker >/dev/null || die "Docker is required to run FriendlyELEC's Linux image tool"

payload_gzip=$1
[ -f "$payload_gzip" ] || die "missing payload: $payload_gzip"
mkdir -p "$2"
output_dir=$(cd "$2" && pwd -P)
asset=OPNsense-26.7.11p1-R5C-v0.1.5-eMMC-Installer.img.gz
payload=OPNsense-26.7.11p1-R5C-v0.1.4-RGE.raw
[ ! -e "$output_dir/$asset" ] && [ ! -e "$output_dir/$asset.sha256" ] ||
    die "the installer already exists in $output_dir"

gzip_sha=149907cbc993c2c2ff18f1d1e3eab0c82e0a96747e46b59b9806434518f57dc8
raw_sha=4bbea9ddf8815354ae9ab3a8727ce7d7b6bc08e2f1e5e58c33b9228076b159f3
firmware=emmc-flasher-images-20260806.tgz
firmware_sha=f2c2c332388f5da148bd9490c24ec3fcb4f09722759afe35907063481fd46b51
sd_fuse_commit=15984aa44ab88a5799a9992993a845c4f442ef22
sd_update_sha=17a834c3270d3d474c6b10a3ccbe6d539ee31a487b60899fde92cc8bb33de35d
container=debian:bookworm-slim@sha256:7c7b2c966bc9ee8cedfeef67e0e279108992c77681fa595db4a9d65c06ccc587

verify() {
    actual=$(shasum -a 256 < "$2") || die "could not hash $2"
    [ "${actual%% *}" = "$1" ] || die "SHA-256 mismatch for $2"
}

verify "$gzip_sha" "$payload_gzip"
work=$(mktemp -d "$output_dir/.r5c-eflasher.XXXXXXXX")
disk=
mounted=no
cleanup() {
    if [ "$mounted" = yes ]; then
        umount "$mount_dir" || true
    fi
    if [ -n "$disk" ]; then
        hdiutil detach "$disk" >/dev/null || {
            printf 'Temporary image is still attached at %s. Build files are in %s.\n' "$disk" "$work" >&2
            return
        }
    fi
    rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

curl -fLsS --retry 3 \
    "https://downloads.friendlyelec.com/os-images/rk3568/images/$firmware" -o "$work/$firmware"
verify "$firmware_sha" "$work/$firmware"
tar -xzf "$work/$firmware" -C "$work"

curl -fLsS --retry 3 \
    "https://raw.githubusercontent.com/friendlyarm/sd-fuse_rk3568/$sd_fuse_commit/tools/aarch64/sd_update" \
    -o "$work/sd_update"
verify "$sd_update_sha" "$work/sd_update"
chmod +x "$work/sd_update"

# Match sd-fuse's default eFlasher size, rounded down to a 1024-byte boundary.
image="$work/installer.img"
dd if=/dev/zero of="$image" bs=1024 count=0 seek=7617187 2>/dev/null
docker run --rm --platform linux/arm64 --network none \
    --mount "type=bind,source=$work,target=/build" --workdir /build "$container" \
    ./sd_update -d installer.img -p eflasher/parameter.txt

# FriendlyELEC's RK3568 layout places the exFAT userdata volume at GPT index 1.
gpt -r show -l "$image" | awk '$3 == 1 && /"userdata"$/ { found=1 } END { exit !found }' ||
    die "installer GPT has no userdata partition at index 1"
attachment=$(hdiutil attach -nomount -nobrowse -imagekey diskimage-class=CRawDiskImage "$image")
disk=$(printf '%s\n' "$attachment" | awk '$1 ~ /^\/dev\/disk[0-9]+$/ && $2 == "GUID_partition_scheme" { print $1 }')
[ -n "$disk" ] || die "could not identify the attached installer image"
partition="${disk}s1"
printf '%s\n' "$attachment" | awk -v partition="$partition" '$1 == partition { found=1 } END { exit !found }' ||
    die "installer userdata partition is missing"

newfs_exfat -v FriendlyARM "/dev/r${partition#/dev/}"
mount_dir="$work/payload"
mkdir "$mount_dir"
# Disk Arbitration does not probe the vendor-specific userdata GPT type.
mount_exfat "$partition" "$mount_dir"
mounted=yes
gzip -dc "$payload_gzip" > "$mount_dir/$payload"
printf '[General]\nautoStart=%s\nautoExit=false\n' "$payload" > "$work/eflasher.conf"
cp "$work/eflasher.conf" "$mount_dir/eflasher.conf"
umount "$mount_dir"
mounted=no

mount_exfat -o rdonly "$partition" "$mount_dir"
mounted=yes
cmp "$work/eflasher.conf" "$mount_dir/eflasher.conf"
verify "$raw_sha" "$mount_dir/$payload"
umount "$mount_dir"
mounted=no
hdiutil detach "$disk"
disk=

gzip -n -3 -c "$image" > "$work/$asset"
gzip -t "$work/$asset"
(cd "$work" && shasum -a 256 "$asset" > "$asset.sha256")
# Link complete files into place without overwriting an existing build.
ln "$work/$asset" "$output_dir/$asset"
ln "$work/$asset.sha256" "$output_dir/$asset.sha256"
printf '%s\n' "$output_dir/$asset"
