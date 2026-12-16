"""Set and verify the v0.1.6 factory and first-boot settings."""

import argparse
from pathlib import Path
from xml.etree import ElementTree as ET


def set_value(parent, name, value):
    element = parent.find(name)
    if element is None:
        element = ET.SubElement(parent, name)
    element.text = value


def configure(path):
    tree = ET.parse(path)
    root = tree.getroot()
    expected = {
        "interfaces/lan/if": "rge0",
        "interfaces/lan/enable": "1",
        "interfaces/lan/ipaddr": "192.168.1.1",
        "interfaces/lan/subnet": "24",
        "interfaces/wan/if": "rge1",
        "interfaces/wan/ipaddr": "dhcp",
    }
    for name, value in expected.items():
        if root.findtext(name) != value:
            raise ValueError(f"{path}: expected {name} = {value}")

    dnsmasq = root.find("dnsmasq")
    if dnsmasq is None:
        dnsmasq = ET.SubElement(root, "dnsmasq")
    set_value(dnsmasq, "enable", "1")
    set_value(dnsmasq, "interface", "lan")
    set_value(dnsmasq, "port", "53053")

    dhcp = dnsmasq.find("dhcp")
    if dhcp is None:
        dhcp = ET.SubElement(dnsmasq, "dhcp")
    set_value(dhcp, "default_fw_rules", "1")
    set_value(dhcp, "authoritative", "1")

    ipv4_ranges = []
    for entry in dnsmasq.findall("dhcp_ranges"):
        if entry.findtext("interface") != "lan":
            raise ValueError(f"{path}: unexpected DHCP range outside LAN")
        if ":" not in entry.findtext("start_addr", ""):
            ipv4_ranges.append(entry)
    if len(ipv4_ranges) > 1:
        raise ValueError(f"{path}: unexpected extra DHCPv4 ranges")

    pool = ipv4_ranges[0] if ipv4_ranges else ET.SubElement(dnsmasq, "dhcp_ranges")
    set_value(pool, "interface", "lan")
    set_value(pool, "start_addr", "192.168.1.100")
    set_value(pool, "end_addr", "192.168.1.199")

    # A supported LAN configuration needs a single IPv4 DHCP server.
    if root.find("dhcpd/lan/enable") is not None:
        raise ValueError(f"{path}: legacy DHCP server is enabled on LAN")
    if root.findtext("OPNsense/Kea/dhcp4/general/enabled") == "1":
        raise ValueError(f"{path}: Kea DHCPv4 is enabled")
    if "lan" in dhcp.findtext("no_interface", "").split(","):
        raise ValueError(f"{path}: LAN is excluded from DHCP")

    system = root.find("system")
    set_value(system, "primaryconsole", "efi")
    set_value(system, "secondaryconsole", "serial")
    set_value(system, "usevirtualterminal", "1")

    ET.indent(tree, space="  ")
    tree.write(path, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    for name in ("usr/local/etc/config.xml", "conf/config.xml"):
        configure(args.root / name)
