# NanoPi R5C v0.1.6 SD candidate

The candidate uses the v0.1.4 OPNsense 26.7.11p1 image, including the native `rge` driver and its FreeBSD 15.1 kernel. The build checks the published v0.1.4 checksum before assembly and compares the first 96 MiB afterward, covering the partition table, boot firmware, and EFI/FAT volume.

## Build

On a FreeBSD arm64 builder with the base C compiler, the `dtc` package and Python 3, run as root with the v0.1.4 release asset and a new output directory. Set `R5C_PYTHON` if the builder provides a versioned Python executable.

```sh
sh release-v0.1.6/build.sh /absolute/path/to/OPNsense-26.7.11p1-R5C-DIAG5-RGE.img.gz /path/to/new-output
```

Verify the output checksum before flashing the compressed image to a spare microSD. The image boots OPNsense directly from SD.

## Validation

A FreeBSD arm64 build verified the UFS filesystem, the R5C PCIe ranges in the packaged DTB, and the byte-for-byte boot prefix. The image's OPNsense template and Dnsmasq binary gave a client on an isolated virtual Ethernet link `192.168.1.169` with gateway `192.168.1.1`. Simulated link and packet counters covered the LED transitions. The checks below require an R5C.

## Board checks

1. Connect an HDMI monitor and a wired USB keyboard before power-on. Start with WAN disconnected. Allow up to five minutes for first boot.
2. After OPNsense starts, SYS should be solid and WL should be off. Plug a DHCP client into LAN. Its LED should turn solid when the link comes up and blink when packets pass. Unplug the cable and check that the LED turns off. Repeat for WAN with a link partner.
3. Renew the LAN client's DHCP lease. It should get `192.168.1.100–192.168.1.199/24` and gateway `192.168.1.1`. Open `https://192.168.1.1`. Repeat with the LAN cable already connected at power-on, then check WAN with an isolated client to confirm it receives no offer from the R5C. The OPNsense GUI manages Dnsmasq and its firewall rules. Both factory and first-boot configuration include the LAN scope.
4. On a firmware build that supplies a usable EFI framebuffer, check for the FreeBSD loader and OPNsense menu. Use the attached keyboard to navigate or select a menu entry. Keyboard enumeration alone validates device attachment.
5. Copy `R5CCON.TXT` from MSDOSBOOT after a clean shutdown. It records EFI and framebuffer messages, detected consoles, USB devices and keyboard driver, LED devices, LAN state and the DHCP listener. Run `/usr/local/sbin/r5c-console-status` from the shell for a current snapshot after reconnecting a device.

## HDMI status

The v0.1.4 hardware log reports `VT: init without driver` and an unattached RK3568 HDMI controller. The `efi_max_resolution="1x1"` loader default suppresses mode changes. FreeBSD attaches both USB xHCI controllers and its keyboard multiplexer, with USB keyboard loading enabled. The candidate keeps serial as the secondary console and asks FreeBSD to use its virtual terminal driver.

The released boot firmware predates the proposed RK3568 VOP2/HDMI support. The [R5C U-Boot patch series](https://mail-archive.com/u-boot%40lists.denx.de/msg580939.html) targets HDMI output and EFI GOP and requires validation through the FreeBSD loader and OPNsense menu. The candidate uses the original verified boot prefix.
