# OPNsense 26.7.11p1 for NanoPi R5C

v0.1.7 adds an RK3568 HDMI console through U-Boot's EFI framebuffer and preserves the v0.1.6 LAN DHCP and front LED support. The board test displayed the OPNsense console at 1920 × 1080. FreeBSD detected a wired Dell KB216 and attached it to the keyboard subsystem.

Both downloads contain the same 4 GiB whole-disk image and bootloader. Use the file labeled for your installation method and verify its matching SHA-256 before writing. Back up the target first. Each method erases the selected disk.

## Boot from microSD

1. Download `OPNsense-26.7.11p1-R5C-v0.1.7-SD.img.gz` and its `.sha256` file into the same directory. On macOS, run `shasum -a 256 -c OPNsense-26.7.11p1-R5C-v0.1.7-SD.img.gz.sha256`. On Linux, use `sha256sum -c` with the same checksum file.
2. Decompress with `gzip -dk OPNsense-26.7.11p1-R5C-v0.1.7-SD.img.gz`. Write the resulting `.img` to the **whole microSD card** with a disk imager. If using macOS `dd`, identify the card with `diskutil list`, unmount it with `diskutil unmountDisk /dev/diskN`, then write it with `sudo dd if=OPNsense-26.7.11p1-R5C-v0.1.7-SD.img of=/dev/rdiskN bs=4m`. Replace `N` with the verified card number. Let the write finish and eject the card.
3. With the R5C powered off, insert the card and attach the HDMI monitor and USB keyboard. Hold **MASK** while applying power, then release it after about three seconds. This selects the microSD firmware when an older bootloader on eMMC takes precedence. [FriendlyELEC boot priority](https://wiki.friendlyelec.com/wiki/index.php/Template:RockchipBootPriority)
4. Allow the first boot to grow the root filesystem and complete setup. Connect a client to the port marked **LAN** and let it obtain an address via DHCP. Open the HTTPS address shown on the OPNsense console.

## Flash to internal eMMC

1. Prepare a separate microSD using FriendlyELEC's **SD boot** image for FriendlyWrt on the NanoPi R5C. Boot FriendlyWrt from that card. Confirm the system is running from the card and its eMMC Tools page identifies the internal eMMC before proceeding. [NanoPi R5C installation guide](https://wiki.friendlyelec.com/wiki/index.php/NanoPi_R5C)
2. Download `OPNsense-26.7.11p1-R5C-v0.1.7-eMMC.img.gz` and its matching `.sha256` file. Verify it with `shasum -a 256 -c OPNsense-26.7.11p1-R5C-v0.1.7-eMMC.img.gz.sha256` on macOS or `sha256sum -c` on Linux.
3. In FriendlyWrt, open **System → eMMC Tools**, select the original `-eMMC.img.gz`, and start the write. The gzip file contains the partition table and bootloader. Leave it compressed and wait for the successful-write confirmation. [FriendlyELEC eMMC Tools](https://wiki.friendlyelec.com/wiki/index.php/FriendlyWrt)
4. Shut the R5C down, remove the FriendlyWrt card, and power on normally with HDMI connected. Allow time for the first boot. Confirm the OPNsense console appears and LAN DHCP works before relying on the installation.

The SD method and HDMI output were verified on an R5C. The eMMC image is byte-identical to the verified SD image. Flashing and booting it on internal eMMC still need a hardware test. The supplied MASK-button boot log enumerated only the SD card in FreeBSD, so use FriendlyWrt for the eMMC write.

## Known boot diagnostics

The board-tested image includes verbose kernel and FAT boot diagnostics. It can report missing CTF metadata and clock-frequency lookup messages, and first boot can take several minutes.
