#!/usr/bin/env bash
# Author: Yevgeniy Goncharov aka m0zgen, http://sys-adm.in
# Upgrade Debian 11 > Debian 12
set -euo pipefail

# Sys env / paths / etc
# -------------------------------------------------------------------------------------------\
PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
SCRIPT_PATH=$(cd `dirname "${BASH_SOURCE[0]}"` && pwd)

LOG="/root/debian11-to-12-upgrade.$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

# Funcs
# -------------------------------------------------------------------------------------------\
die() { echo "ERROR: $*" >&2; exit 1; }
info() { echo -e "\n==> $*\n"; }

require_root() {
  [[ "${EUID:-$(id -u)}" -eq 0 ]] || die "Run as root."
}

detect_debian() {
  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
  else
    die "/etc/os-release not found."
  fi

  [[ "${ID:-}" == "debian" ]] || die "This script supports Debian only (ID=debian)."
  [[ "${VERSION_CODENAME:-}" == "bullseye" ]] || die "This script is for Debian 11 (bullseye). Found: ${VERSION_CODENAME:-unknown}"
}

check_free_space() {
  # Require at least 2GB free on /
  local avail_kb
  avail_kb="$(df --output=avail / | tail -1 | tr -d ' ')"
  [[ "$avail_kb" -ge $((2 * 1024 * 1024)) ]] || die "Not enough free space on /. Need >=2GB free."
}

backup_apt_files() {
  info "Backing up APT sources"
  local ts="/root/apt-sources-backup.$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$ts"
  [[ -f /etc/apt/sources.list ]] && cp -a /etc/apt/sources.list "$ts/sources.list.bak"
  [[ -d /etc/apt/sources.list.d ]] && cp -a /etc/apt/sources.list.d "$ts/sources.list.d.bak"
  echo "Backup saved to: $ts"
}

disable_non_debian_lists() {
  info "Disabling non-Debian sources in /etc/apt/sources.list.d (moving *.list -> *.list.disabled)"

  shopt -s nullglob
  local f
  for f in /etc/apt/sources.list.d/*.list; do
    # Keep only Debian official lists if any exist (rare in .d), otherwise disable all.
    # We detect by content.
    if grep -Eq 'deb\s+http(s)?://(deb|security)\.debian\.org/' "$f"; then
      echo "Keeping Debian list: $f"
      continue
    fi
    echo "Disabling: $f"
    mv -v "$f" "$f.disabled"
  done
  shopt -u nullglob
}

rewrite_sources_list_to_bookworm() {
  info "Rewriting /etc/apt/sources.list to Debian 12 (bookworm)"

  # Backup current sources.list (again, local)
  [[ -f /etc/apt/sources.list ]] && cp -a /etc/apt/sources.list "/etc/apt/sources.list.prebookworm.$(date +%Y%m%d-%H%M%S).bak" || true

  cat >/etc/apt/sources.list <<'EOF'
deb http://deb.debian.org/debian bookworm main
deb http://deb.debian.org/debian bookworm-updates main
deb http://security.debian.org/debian-security bookworm-security main
EOF

  echo "New /etc/apt/sources.list:"
  cat /etc/apt/sources.list
}

apt_refresh_and_upgrade() {
  info "Refreshing package lists"
  apt-get update

  info "Upgrading (safe step)"
  DEBIAN_FRONTEND=noninteractive apt-get -y upgrade

  info "Full upgrade (handles dependencies, kernel, removals)"
  DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade
}

post_checks() {
  info "Post-upgrade quick checks"
  echo "OS release:"
  cat /etc/os-release || true
  echo
  echo "Kernel:"
  uname -r || true
  echo
  echo "APT policy for linux-image-amd64 (should be 6.1 on bookworm):"
  apt-cache policy linux-image-amd64 | sed -n '1,80p' || true
}

offer_reboot() {
  info "Upgrade steps completed."
  echo "Log saved to: $LOG"
  echo
  read -r -p "Reboot now? [y/N]: " ans
  if [[ "${ans,,}" == "y" ]]; then
    info "Rebooting..."
    reboot
  else
    echo "Reboot skipped. Please reboot manually when ready."
  fi
}

main() {
  require_root
  detect_debian
  check_free_space

  info "Debian 11 (bullseye) -> Debian 12 (bookworm) upgrade starting"
  echo "Log: $LOG"

  backup_apt_files
  disable_non_debian_lists
  rewrite_sources_list_to_bookworm
  apt_refresh_and_upgrade
  post_checks
  offer_reboot
}

# Runner
# -------------------------------------------------------------------------------------------\
main "$@"
