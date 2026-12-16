"""Prepare a disposable DIAG4 image root for a Realtek driver test."""

import argparse
from pathlib import Path
import re
import shutil
from xml.etree import ElementTree


def configure_xml(path, driver):
    tree = ElementTree.parse(path)
    root = tree.getroot()
    settings = root
    for key in ("OPNsense", "Interfaces", "settings"):
        child = settings.find(key)
        if child is None:
            child = ElementTree.SubElement(settings, key)
        settings = child
    for key in (
        "disablechecksumoffloading",
        "disablesegmentationoffloading",
        "disablelargereceiveoffloading",
    ):
        value = settings.find(key)
        if value is None:
            value = ElementTree.SubElement(settings, key)
        value.text = "1"

    for port, role in enumerate(("lan", "wan")):
        interface = root.find(f"interfaces/{role}/if")
        if interface is None or interface.text != f"re{port}":
            raise SystemExit(f"{path}: expected {role} on re{port}")
        interface.text = f"{driver}{port}"
    ElementTree.indent(tree, space="  ")
    tree.write(path, encoding="utf-8", xml_declaration=True)


def add_interface_trace(path):
    source = path.read_text()
    begin = source.index("function interface_configure(")
    end = source.index("\nfunction ", begin + 1)
    function = source[begin:end]
    for line, phase in {
        "    $ifconfig_details = legacy_interfaces_details();": "collect-details",
        "        mwexecf($mac_frmt, $mac_args);": "set-mac",
        "    _interfaces_hardware($realhwif, $ifconfig_details);": "set-offloads",
        "            interface_dhcp_configure($interface);": "start-dhcp",
        "            interface_static_configure($interface, $wancfg);": "assign-address",
    }.items():
        marker = f'if (function_exists("r5c_diag_phase")) r5c_diag_phase("interface $interface ($device) {phase}'
        indent = line[:len(line) - len(line.lstrip())]
        if function.count(line) != 1:
            raise SystemExit(f"{path}: cannot instrument {phase}")
        function = function.replace(
            line, f'{indent}{marker} begin");\n{line}\n{indent}{marker} end");', 1
        )
    path.write_text(source[:begin] + function + source[end:])


def configure(root, driver):
    factory = root / "usr/local/etc/config.xml"
    active = root / "conf/config.xml"
    if not active.exists():
        active.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(factory, active)
        active.chmod(0o640)

    for name in ("conf/config.xml", "usr/local/etc/config.xml"):
        configure_xml(root / name, driver)
    loader = root / "boot/loader.conf.local"
    if driver == "re":
        with loader.open("a") as config:
            config.write('\nhw.re.max_rx_mbuf_sz="2048"\n')
    else:
        config = loader.read_text()
        config = re.sub(r"^if_re_(?:load|name)=.*\n", "", config, flags=re.MULTILINE)
        loader.write_text(config + '\nif_rge_load="YES"\n')
        # rge already handles a blank EEPROM in the driver itself.
        rc = root / "usr/local/etc/rc"
        rc.write_text(rc.read_text().replace("/usr/local/sbin/r5c-stable-mac\n", ""))
        for name in ("r5c-diag-marker", "r5c-diag-performance", "r5c-diag-netlog", "r5c-diag-bootwatch"):
            script = root / "usr/local/sbin" / name
            source = script.read_text()
            source = re.sub(r"\bre([01])\b", r"rge\1", source)
            source = source.replace("re[01]", "rge[01]").replace("dev.re.", "dev.rge.")
            script.write_text(source)
    add_interface_trace(root / "usr/local/etc/inc/interfaces.inc")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("driver", choices=("re", "rge"))
    options = parser.parse_args()
    configure(options.root, options.driver)
