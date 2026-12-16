"""Replace the U-Boot FIT in a verified v0.1.6 NanoPi R5C SD image."""

import argparse
import gzip
import hashlib
from pathlib import Path
from shutil import copyfileobj
from tempfile import TemporaryDirectory


MIB = 1024 * 1024
FIT_OFFSET = 8 * MIB
FIT_SLOT_SIZE = 4 * MIB
FIT_MAGIC = bytes.fromhex("d00dfeed")
BASE_SHA256 = "c00e18ecd4dca7d650f2ae3acf022330d8d74982bc8f706ec690a15eb92e67f1"
ASSET_NAME = "OPNsense-26.7.11p1-R5C-v0.1.7-HDMI-test2.img.gz"


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(MIB), b""):
            digest.update(block)
    return digest.hexdigest()


def assemble(base, firmware, output):
    if sha256(base) != BASE_SHA256:
        raise ValueError("Expected the official v0.1.6 SD image")
    fit = firmware.read_bytes()
    if not len(FIT_MAGIC) < len(fit) <= FIT_SLOT_SIZE or not fit.startswith(FIT_MAGIC):
        raise ValueError("Expected a U-Boot FIT that fits the 4 MiB slot")

    output.mkdir()
    with TemporaryDirectory(dir=output) as temporary:
        candidate = Path(temporary) / ASSET_NAME
        with gzip.open(base, "rb") as original, candidate.open("wb") as target:
            prefix = original.read(FIT_OFFSET)
            old_fit = original.read(len(fit))
            if len(prefix) != FIT_OFFSET or not old_fit.startswith(FIT_MAGIC):
                raise ValueError("Missing v0.1.6 FIT at the expected offset")
            with gzip.GzipFile(filename="", mode="wb", fileobj=target,
                               compresslevel=3, mtime=0) as compressed:
                compressed.write(prefix)
                compressed.write(fit)
                copyfileobj(original, compressed, length=MIB)

        verify(base, fit, candidate)
        sha_path = candidate.with_name(ASSET_NAME + ".sha256")
        sha_path.write_text(f"{sha256(candidate)}  {ASSET_NAME}\n")
        candidate.rename(output / candidate.name)
        sha_path.rename(output / sha_path.name)


def verify(base, fit, candidate):
    with gzip.open(base, "rb") as original, gzip.open(candidate, "rb") as result:
        if original.read(FIT_OFFSET) != result.read(FIT_OFFSET):
            raise ValueError("Boot prefix differs before the FIT")
        original.seek(FIT_OFFSET + len(fit))
        if result.read(len(fit)) != fit:
            raise ValueError("The packaged U-Boot FIT differs from the build")
        for block in iter(lambda: original.read(MIB), b""):
            if block != result.read(len(block)):
                raise ValueError("Image differs after the FIT")
        if result.read(1):
            raise ValueError("Output is longer than the base image")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("firmware", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    assemble(args.base, args.firmware, args.output)
    print(args.output / ASSET_NAME)
