# BetterYaST

A single-file Bash TUI for managing core network services on **openSUSE Leap 16.0**, built on top of `dialog`.

It's meant as a fast, keyboard-driven alternative when you don't want to click through full YaST modules or hand-edit half a dozen config files over SSH.

## Requirements

- **OS:** openSUSE Leap 16.0 (the script checks `/etc/os-release` on startup and exits on other systems)
- **Privileges:** `root` (or `sudo`)
- **UI:** `dialog` (installed automatically via `zypper` if missing)

Service packages (`samba`, `bind`, `dhcp-server`, `vsftpd`, `firewalld`) don't need to be pre-installed — each module checks for its package and offers to install it with `zypper` (stopping `packagekitd` first if it's holding the lock).

## Usage

```bash
chmod +x betteryast.sh
sudo ./betteryast.sh
```

The interface defaults to Polish (`PL`) and can be switched to English (`EN`) at any time from the main menu.

## What it manages

Every module opens a service dashboard showing systemd status (`active`/`enabled`), quick stats, and controls to start, stop, restart, or toggle autostart.

- **Samba (`smb`)** — Create and edit shares in `/etc/samba/smb.conf`, toggle share parameters, manage Samba users (including creating missing system accounts), set global workgroup/interface options, and validate config with `testparm -s`.
- **DNS (`named`)** — Create forward and reverse zones in `/etc/named.conf` and `/var/lib/named/master`, add/delete DNS records with automatic SOA serial increments, toggle IPv4/IPv6, configure forwarders and `allow-query`, and validate with `named-checkconf`.
- **DHCP (`dhcpd`)** — Add subnets to `/etc/dhcpd.conf`, manage subnet options (`routers`, DNS, etc.) and MAC-to-IP host reservations, bind interfaces in `/etc/sysconfig/dhcpd`, and validate with `dhcpd -t`.
- **FTP (`vsftpd`)** — Configure `/etc/vsftpd.conf` across anonymous access, local user permissions, passive port ranges, connection limits, and SSL/TLS (including generating a self-signed cert at `/etc/ssl/private/vsftpd.pem`).
- **Firewall (`firewalld`)** — Manage services, ports, and rich rules in the active zone, change the default zone, and toggle masquerading or panic mode. Individual service modules also include shortcuts to open their ports in `firewalld`.

## Notes

- Because `betteryast.sh` edits system configs directly (`/etc/named.conf`, `/etc/dhcpd.conf`, `/etc/samba/smb.conf`, `/etc/vsftpd.conf`), back up existing production configs before making major changes.
