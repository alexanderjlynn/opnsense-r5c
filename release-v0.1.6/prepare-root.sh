#!/bin/sh
# Prepare the mounted root of a clean v0.1.4 RGE SD image.
set -eu

[ "$#" -eq 1 ] || { echo "Usage: sh $0 MOUNTED_IMAGE_ROOT" >&2; exit 2; }
root=$1
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
dtb="$root/boot/dtb/rockchip/rk3568-nanopi-r5c.dtb"
loader="$root/boot/loader.conf.local"
test -s "$root/boot/modules/if_rge.ko"
test -x "$root/usr/local/sbin/dnsmasq"
test -x "$root/usr/local/etc/rc.d/dnsmasq"
grep -Fxq 'if_rge_load="YES"' "$loader"
if grep -Eq '^if_re_load="YES"' "$loader"; then
    echo "Expected the v0.1.4 RGE image." >&2
    exit 1
fi
grep -qs 'ukbd_load="YES"' "$root/boot/loader.conf" "$loader"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

"${R5C_PYTHON:-python3}" "$here/configure.py" "$root"
grep -Fxq 'kern.vty="vt"' "$loader" || printf '\nkern.vty="vt"\n' >> "$loader"

# Set stable gpioled(4) names on the known R5C nodes. Update a copy first.
cp "$dtb" "$work/r5c.dtb"
chmod u+w "$work/r5c.dtb"
while read -r node label; do
    fdtput -t s "$work/r5c.dtb" "/gpio-leds/$node" label "$label"
    fdtput -t s "$work/r5c.dtb" "/gpio-leds/$node" default-state off
    test "$(fdtget -t s "$work/r5c.dtb" "/gpio-leds/$node" label)" = "$label"
done << 'LEDS'
led-power r5c-sys
led-lan r5c-lan
led-wan r5c-wan
led-wlan r5c-wl
LEDS
install -m 0444 "$work/r5c.dtb" "$dtb"

cc -std=gnu11 -O2 -Wall -Wextra -Werror "$here/r5c-leds.c" -o "$work/r5c-leds"
install -m 0555 "$work/r5c-leds" "$here/r5c-console-status" "$root/usr/local/sbin/"
hooks="$root/usr/local/etc/rc.syshook.d"
mkdir -p "$hooks/start" "$hooks/stop"
install -m 0555 "$here/90-r5c-front-panel" "$hooks/start/"
install -m 0555 "$here/10-r5c-front-panel" "$hooks/stop/"
