# Debian 11 → Debian 12 Upgrade Script (Bullseye → Bookworm)

Script to migrate a server from **Debian 11 (bullseye)** to **Debian 12 (bookworm)**.

It is designed for **infrastructure / edge servers** (DNS, load balancers, etc.) where you want a clean and predictable upgrade path:

- disable 3rd-party repos during the OS upgrade
- switch official Debian repositories to Bookworm
- run a safe upgrade followed by a full upgrade
- keep logs and create backups of APT source configuration

---

## Why this script exists

Upgrading Debian in-place is usually straightforward, but on real servers you often have:

- custom repos (HashiCorp, etc.)
- mixed environments
- older direct firewall rules / nftables differences
- strict requirements for reproducibility

This script automates the boring, error-prone parts of the process and leaves you with a clean Debian 12 base.

---

## What the script does

✅ Verifies the host is **Debian 11 (bullseye)**  
✅ Checks there is enough free disk space on `/`  
✅ Creates a backup of:
- `/etc/apt/sources.list`
- `/etc/apt/sources.list.d/`

✅ Disables non-Debian repositories by renaming:
- `*.list` → `*.list.disabled`
  (keeps Debian official lists if present)

✅ Rewrites `/etc/apt/sources.list` to Debian 12:
- `bookworm`
- `bookworm-updates`
- `bookworm-security`

✅ Runs:
- `apt-get update`
- `apt-get upgrade`
- `apt-get full-upgrade`

✅ Writes a full upgrade log to:
- `/root/debian11-to-12-upgrade.YYYYMMDD-HHMMSS.log`

✅ Prompts for reboot at the end

---

## Requirements

- Debian GNU/Linux **11 (bullseye)**
- Root privileges
- At least **2–3 GB** of free disk space on `/`
- Reliable network connectivity to Debian mirrors

---

## Usage

1) Copy the script to the server
2) Run it

After reboot verify upgrade:

```shell
cat /etc/os-release
uname -r
```

Expected:

- VERSION_CODENAME=bookworm
- Kernel typically 6.1.x (Debian 12 LTS kernel)

## Restoring third-party repositories

```shell
ls -1 /etc/apt/sources.list.d/*.disabled
mv /etc/apt/sources.list.d/<repo>.list.disabled /etc/apt/sources.list.d/<repo>.list
apt update
```

Note: ⚠️ Make sure the repo supports Debian 12 (bookworm).

## About firewalld / nftables after upgrade

On some systems, old persistent firewalld direct rules may break startup after upgrade
(especially rules referencing old NAT chains).

If firewalld fails to start and logs mention python-nftables + missing chains,
you may need to remove the broken persistent direct rules:

```shell
cp -a /etc/firewalld/direct.xml /root/direct.xml.backup
rm -f /etc/firewalld/direct.xml
systemctl start firewalld
```