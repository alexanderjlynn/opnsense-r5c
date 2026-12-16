# Build the NanoPi R5C v0.1.5 eMMC installer

Download the [v0.1.4 RGE SD-card image](https://github.com/alexanderjlynn/opnsense-r5c/releases/tag/v0.1.4). On macOS with Docker running, build the eMMC installer with the following command.

```sh
./release-26.7.11p1/build-emmc-installer.sh \
  ~/Downloads/OPNsense-26.7.11p1-R5C-DIAG5-RGE.img.gz \
  ./build-artifacts/26.7.11p1/v0.1.5
```

The build pins and verifies the v0.1.4 gzip, the FriendlyELEC RK3568 eFlasher partition archive and the `sd_update` tool. It uses the vendor GPT layout and formats the first partition as exFAT, following FriendlyELEC's RK3568 `sd-fuse` tooling. The builder puts the exact 4 GiB OPNsense disk image in the `FriendlyARM` partition as a `.raw` file. The stock eFlasher starts that file from `eflasher.conf`. The builder remounts the image read-only to verify the raw payload hash and autostart file before compressing it and writing the release checksum. [FriendlyELEC RK3568 image tools](https://github.com/friendlyarm/sd-fuse_rk3568/tree/15984aa44ab88a5799a9992993a845c4f442ef22) · [eFlasher documentation](https://wiki.friendlyelec.com/wiki/index.php/EFlasher)

The output is a microSD installer for the NanoPi R5C. Booting it automatically overwrites the onboard eMMC. See the [v0.1.5 release](https://github.com/alexanderjlynn/opnsense-r5c/releases/tag/v0.1.5) for installation and recovery steps.
