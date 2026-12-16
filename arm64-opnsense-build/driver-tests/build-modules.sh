#!/bin/sh
# Compile these driver tests against an already-built OPNsense SMP-ARM kernel.
set -eu
if [ "$#" -ne 3 ]; then
    echo "Usage: sh $0 OPNsense-src kernel-object-directory NEW-output-directory" >&2
    exit 2
fi
src=$(realpath "$1")
kernel_obj=$(realpath "$2")
test "$(git -C "$src" rev-parse HEAD)" = 650e2eeef1259d7f464e71df1cf5bbf10e31f71a
test -r "$kernel_obj/opt_global.h"
mkdir "$3"
cd "$3"
work=$(pwd)
mkdir -p vendor native/sys/dev/rge native/sys/modules/rge

fetch -o re.tar.gz https://codeload.github.com/alexdupre/rtl_bsd_drv/tar.gz/5a108ea
test "$(sha256 -q re.tar.gz)" = b018d1ed951c76c78e2089aade67dbd1df7caecb706b2aea4e6a35fd69fdff3d
tar -C vendor --strip-components=1 -xf re.tar.gz

rge_pin=3d53be8a0df4ae91c37bee82963eedd7b5f3c0e9
rge_url=https://raw.githubusercontent.com/freebsd/freebsd-src/$rge_pin/sys
for file in if_rge.c if_rge_debug.h if_rge_hw.c if_rge_hw.h if_rge_microcode.h \
    if_rge_stats.c if_rge_stats.h if_rge_sysctl.c if_rge_sysctl.h if_rge_vendor.h \
    if_rgereg.h if_rgevar.h; do
    fetch -o "native/sys/dev/rge/$file" "$rge_url/dev/rge/$file"
done
fetch -o native/sys/modules/rge/Makefile "$rge_url/modules/rge/Makefile"
sed -i '' 's@\${SRCTOP}/sys/dev/rge@\${.CURDIR}/../../dev/rge@' native/sys/modules/rge/Makefile

for module_dir in vendor native/sys/modules/rge; do
    make -C "$work/$module_dir" -j4 SYSDIR="$src/sys" SRCTOP="$src" KERNBUILDDIR="$kernel_obj"
done
printf '%s\n' "$work/vendor/if_re.ko" "$work/native/sys/modules/rge/if_rge.ko"
