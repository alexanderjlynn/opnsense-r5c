# OPNsense 26.7.11p1 DIAG3 RE198

This source builds the NanoPi R5C SD image with FreeBSD 15.1-RELEASE-p8 and the board-tested Realtek 1.98 module. The release image was validated on hardware, with 367 Mbps and 601 retransmissions in one 10-second TCP stream from a gigabit LAN client to iperf3 running on the R5C. This measures LAN receive throughput.

Download the build-input archive and its SHA-256 sidecar from the release. Verify the checksum before use. The archive freezes the signed upstream ARM64 base, the R5C kernel set and board DTB, the boot sectors from the prior validated DIAG release, and the package versions used for 26.7.11p1. It includes the legacy Realtek package extracted from the prior validated DIAG image. Build keys and device logs are excluded.

On native FreeBSD arm64, install Git and pkg and run the build as root. The build takes an absolute input path and a new working directory.

```sh
sh release-26.7.11p1/build.sh /absolute/path/to/OPNsense-26.7.11p1-R5C-DIAG3-RE198-build-inputs.tar.gz /root/r5c-rebuild
```

To recompile the kernel from the pinned OPNsense 26.7.11 source and the repository's R5C device tree and PCIe patches, run the same command with `REBUILD_KERNEL=yes` and a new working directory. The old U-Boot boot sectors come from the v0.1.2 DIAG image. The local U-Boot fragments and source pin are in `arm64-opnsense-build/u-boot-nanopi-r5c`. The ARM packages use the Walker repository's 26.7 snapshots and the OPNsense upstream source repositories. Installed versions are listed in the input archive.

The build uses a new UFS filesystem and timestamps. Use the release image and its SHA-256 sidecar to obtain the same image used for the hardware test.
