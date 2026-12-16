#!/bin/sh
# Build the 26.7.11p1 RE198 image on a native FreeBSD arm64 builder.
set -eu

if [ "$#" -ne 2 ]; then
    echo "Usage: sh $0 /absolute/path/to/build-inputs.tar.gz /path/to/new-build-directory" >&2
    exit 2
fi
[ "$(id -u)" = 0 ] && [ "$(uname -s):$(uname -p)" = "FreeBSD:aarch64" ] || {
    echo "This image requires a native FreeBSD aarch64 builder and root for UFS assembly." >&2
    exit 1
}
release_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
repo_dir=$(CDPATH= cd -- "$release_dir/.." && pwd)
inputs=$1
mkdir "$2"
build_dir=$(CDPATH= cd -- "$2" && pwd)
export R5C_RELEASE_WORK=$build_dir

tar -C "$build_dir" -xf "$inputs"
if [ ! -e "$build_dir/tools/.git" ]; then
    git clone --depth 1 --branch 26.7.11 ${OPNSENSE_TOOLS_URL:-https://github.com/opnsense/tools.git} "$build_dir/tools"
fi
test "$(git -C "$build_dir/tools" rev-parse HEAD)" = 2fee0462869fbee0bf9159f4e4119e21cb2ddf2d

if [ "${REBUILD_KERNEL:-no}" = yes ]; then
    git clone --depth 1 --branch 26.7.11 https://github.com/opnsense/src.git "$build_dir/src"
    test "$(git -C "$build_dir/src" rev-parse HEAD)" = 650e2eeef1259d7f464e71df1cf5bbf10e31f71a
    OPNSENSE_RELEASE=26.7.11 ROOTDIR="$build_dir" sh "$repo_dir/arm64-opnsense-build/apply-r5c-source.sh"
fi

tools_dir=$build_dir/tools
cp "$repo_dir/arm64-opnsense-build/opnsense-confs/extras.conf" "$tools_dir/config/26.7/extras.conf"
sed '/^export PRODUCT_WANTS=/s/=.*/=""/' "$repo_dir/arm64-opnsense-build/opnsense-confs/R5C_DIAG.conf" > "$tools_dir/device/R5C_DIAG.conf"
cp "$release_dir/arm.sh" "$tools_dir/build/arm.sh"
sed -i '' 's@^export TARGETDIRPREFIX=.*@export TARGETDIRPREFIX="${R5C_RELEASE_WORK}/output"@' "$tools_dir/build/common.sh"

output_sets=$build_dir/output/26.7/aarch64/sets
mkdir -p "$output_sets"
cp "$build_dir"/sets/* "$output_sets/"
# These settings are exported by the regular R5C build entry point too.
export OPNSENSE_RELEASE=26.7.11
. "$repo_dir/arm64-opnsense-build/env.sh"
export PRINT_ENV_SKIP=1

make_image()
{
    make -C "$tools_dir" ROOTDIR="$build_dir" STAGEDIRPREFIX="$build_dir/stage" \
        SETTINGS=26.7 SRCBRANCH=HEAD DEVICE=R5C_DIAG BARE=1 \
        PRIVKEY="$build_dir/repo.key" PUBKEY="$build_dir/r5c-builder.pub" "$@"
}

if [ "${REBUILD_KERNEL:-no}" = yes ]; then
    make_image VERSION=26.7.11 kernel-r5c
fi
make_image VERSION=26.7.11p1 arm-4G
image=$build_dir/output/26.7/aarch64/images/OPNsense-26.7.11p1-arm-aarch64-R5C_DIAG.img
sh "$repo_dir/arm64-opnsense-build/verify-r5c-dtb.sh" image "$image"
printf '%s\n' "$image"
