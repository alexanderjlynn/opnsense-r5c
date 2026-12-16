# NanoPi R5C v0.1.7 HDMI and USB console test 2

This SD image uses the v0.1.6 OPNsense system. Its U-Boot firmware initializes RK3568 VOP2 and HDMI, exposes the framebuffer through EFI GOP, and keeps the display active through the FreeBSD handoff. The firmware starts USB and enables the keyboard on its console. A USB2 PHY patch enables the UTMI clock and host mode for the RK3568 port associated with the OHCI descriptor failures in the v0.1.6 board log.

The first board test attached a Dell KB216 keyboard as `hkbd0`. FreeBSD reported `VT: init without driver` and had no `/dev/ttyv0`. Test 2 increases the HDMI hot-plug probe timeout, tries 720p60 when a connected monitor's EDID fails, and records the probe and EFI GOP registration on the SD card.

The assembly script replaces only the U-Boot FIT at 8 MiB. It verifies the official v0.1.6 SHA-256 and compares every byte outside the new FIT. The R5C's original SPL, partition table, EFI loader and OPNsense filesystem are preserved. The FIT carries the rebuilt U-Boot, its R5C device tree and Rockchip BL31 v1.46.

## Build

Run the following from the repository root on an ARM64 host with Docker. Set `out` to an existing directory for build outputs.

```sh
out=/absolute/path/to/build-outputs
docker build --platform linux/arm64 -t r5c-hdmi-builder release-v0.1.7
docker run --rm --platform linux/arm64 \
  --mount "type=bind,source=$PWD,target=/source,readonly" \
  --mount "type=bind,source=$out,target=/out" \
  r5c-hdmi-builder sh /source/release-v0.1.7/build-firmware.sh /out/firmware
python3 release-v0.1.7/assemble.py \
  /absolute/path/to/OPNsense-26.7.11p1-R5C-v0.1.6-RGE.img.gz \
  "$out/firmware/u-boot.itb" "$out/v0.1.7-test"
```

The driver uses Daniel Golle and Dang Huynh's nine-patch [R5C HDMI series](https://lists.u-boot-project.org/pipermail/u-boot/2026-July/625336.html) on its published base. Alex A. Mihaylov's [RK3568 follow-up](https://lore-kernel.gnuweeb.org/u-boot/20261207095117.236795-3-minimumlaw%40rambler.ru/T/) supplies the USB host and framebuffer allocation changes. The display-mode limit from that follow-up is adapted to the July driver, which already supplies the VOP2 bind callback.

## Build validation

The documented build reproduced the FIT byte for byte. All eight FIT component hashes verified, and the compiled device tree enables VOP2, HDMI and the second USB2 PHY's OTG port. U-Boot's EFI graphics self-test passed with an emulated display. A separate boot passed a 1280 × 1024 EFI framebuffer to the FreeBSD arm64 loader. FreeBSD also attached an emulated USB keyboard. The physical RK3568 display and input checks are below.

## Board validation

1. Verify the image checksum and flash it to a spare microSD. Connect an HDMI monitor and a wired USB keyboard directly to the R5C before power-on. Hold **MASK** while applying power, then release it after about three seconds. This selects the microSD firmware when a bootable mainline U-Boot is present on eMMC. [FriendlyELEC boot priority](https://wiki.friendlyelec.com/wiki/index.php/Template:RockchipBootPriority)
2. Look for the v0.1.7 HDMI diagnostic banner in U-Boot. Let it continue into the FreeBSD loader and OPNsense menu. Record the last visible stage if the display goes blank.
3. At the OPNsense console, use the keyboard to select a menu entry. If input fails, test the other USB port. Keyboard attachment appears as `ukbd` or `hkbd` in the logs. Menu input confirms that keystrokes reach the console.
4. After a clean shutdown, collect `R5CVID.TXT`, `R5CCON.TXT`, and `R5CRC.TXT` from MSDOSBOOT. `R5CV017.OK` identifies test 2, and `R5CVID.TXT` records the hot-plug result, mode setup and whether U-Boot installed EFI GOP. A working framebuffer handoff should show `VT(efifb)` and `/dev/ttyv0`. `R5CEFI.OK` marks the firmware's handoff to the EFI loader.

### Verify which firmware ran

Check `smbios.bios.version` in `R5CRC.TXT`. Test 2 reports `2026.07-r5c-hdmi-rc2` and writes `R5CV017.OK` before starting USB. Plain `2026.07` with a missing marker means the boot used an older firmware. It can still start OPNsense from the SD card because its storage and EFI boot selection happen after U-Boot is running. Repeat the test with the MASK-button boot.

If the marker and firmware suffix are still missing, verify the firmware bytes on the card. On macOS, with the card mounted as MSDOSBOOT, read the FIT slot from the parent disk.

```sh
sd_disk=$(diskutil info -plist /Volumes/MSDOSBOOT | plutil -extract ParentWholeDisk raw -)
sudo dd "if=/dev/r$sd_disk" bs=512 skip=16384 count=2454 | shasum -a 256
```

The test 2 FIT SHA-256 is `7f6a6eccff28684bd49401fa7b1bfc12fe5e0b05c67a8df6aebd4506b0561366`.
