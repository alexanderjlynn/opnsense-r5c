#!/bin/sh
# Run on the native FreeBSD builder with a verified, clean DIAG3 or DIAG4 image.
set -eu

if [ "$#" -ne 4 ]; then
    echo "Usage: sh $0 re|rge BASE.img DRIVER.ko NEW-OUTPUT.img" >&2
    exit 2
fi
[ "$(uname -s):$(uname -p)" = FreeBSD:aarch64 ] && [ "$(id -u)" = 0 ] || exit 1
driver=$1
source_image=$2
module=$3
output_image=$4
case "$driver" in re|rge) ;; *) exit 2 ;; esac
test ! -e "$output_image"
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
python=${R5C_PYTHON:-python3}

root=$(mktemp -d)
device=
cleanup()
{
    if [ -n "$device" ]; then
        umount "$root/dev" 2>/dev/null || :
        umount "$root" 2>/dev/null || :
        mdconfig -d -u "$device" || :
    fi
    rmdir "$root" 2>/dev/null || :
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

cp "$source_image" "$output_image"
device=$(mdconfig -a -t vnode -f "$output_image")
mount "/dev/${device}s2a" "$root"
"$python" "$script_dir/configure.py" "$root" "$driver"
mount -t devfs devfs "$root/dev"
for pkg_name in realtek-re-kmod realtek-re-kmod198; do
    if chroot "$root" /usr/local/sbin/pkg-static info -e "$pkg_name"; then
        chroot "$root" /usr/local/sbin/pkg-static -o RUN_SCRIPTS=false delete -y "$pkg_name"
    fi
done
install -m 0444 "$module" "$root/boot/modules/if_${driver}.ko"
kldxref "$root/boot/modules"

chroot "$root" /usr/local/bin/php -n -l /usr/local/etc/inc/interfaces.inc
sh -n "$root/usr/local/etc/rc"
test -s "$root/boot/modules/if_${driver}.ko"
chroot "$root" /usr/local/sbin/pkg-static check -dan

# Confirm the supplied module resolves against the image's own kernel.
symbols=$(mktemp -d)
nm -u "$module" | awk '{print $NF}' | sort -u > "$symbols/required"
nm "$root/boot/kernel/kernel" | awk '{print $NF}' | sort -u > "$symbols/available"
comm -23 "$symbols/required" "$symbols/available" > "$symbols/missing"
if [ -s "$symbols/missing" ]; then
    cat "$symbols/missing" >&2
    exit 1
fi
rm "$symbols/required" "$symbols/available" "$symbols/missing"
rmdir "$symbols"

umount "$root/dev"
umount "$root"
fsck_ufs -fn "/dev/${device}s2a"
mdconfig -d -u "$device"
device=
cmp -n 100663296 "$source_image" "$output_image"
sh "$script_dir/../verify-r5c-dtb.sh" image "$output_image"
printf '%s\n' "$output_image"
