# Driver tests for the R5C

The DIAG5 RGE image booted on a NanoPi R5C and received 466 Mbps with zero TCP retransmissions in a ten-second, single-stream test from a gigabit USB Ethernet adapter. This was a LAN endpoint test. Both driver variants use OPNsense 26.7.11p1 and the same FreeBSD 15.1-p8 SMP-ARM kernel. Use a spare SD card and leave WAN disconnected for the first test.

Allow at least five minutes for the first boot. OPNsense migrates its factory configuration before assigning the LAN address or starting the GUI. To distinguish a slow start from a stall, compare the current boot time with the last watchdog timestamp. A fresh `R5CRC.OK` confirms startup reached the final checkpoint.

- **RE1102-2K** uses vendor driver 1102.01 revision 3 compiled against the exact OPNsense kernel sources and options. It uses the driver's 2 KiB RX buffer limit with standard 1500-byte MTU. Checksum offload, TSO, and LRO are disabled explicitly.
- **RGE** uses FreeBSD's native rge driver from the pinned stable/15 source, compiled against those same OPNsense headers. The image assigns LAN to rge0 and WAN to rge1 and uses the same offload settings. The vendor package is removed in both variants so the experimental module has a single loader path.

Compile both modules on a native arm64 FreeBSD builder using the source and object directories from the OPNsense kernel build. The released RGE image was assembled from DIAG4 RE1102. The assembler also accepts a fresh v0.1.3 DIAG3 RE198 image, which keeps DIAG3's earlier startup logging. Verify the base image's checksum before decompressing it. The assembly commands check module references against the image kernel and verify the device tree and UFS filesystem.

```sh
sh build-modules.sh /absolute/opnsense-src /absolute/kernel-objects /tmp/r5c-driver-build
sh assemble.sh re /absolute/BASE.img /tmp/r5c-driver-build/vendor/if_re.ko RE1102-2K.img
sh assemble.sh rge /absolute/BASE.img /tmp/r5c-driver-build/native/sys/modules/rge/if_rge.ko RGE.img
```

The assembler uses Python 3 from the builder. Set R5C_PYTHON when the executable has a version suffix. Firmware updates can replace the compatible kernel and require a rebuilt experimental module.

If a test stops before the GUI, preserve the `R5C*.TXT` files. The phase log includes MAC, offload, DHCP, and static address operations. Report whether LAN was connected at power-on.
