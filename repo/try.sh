#!/bin/sh
# Installs xtermium from the repository as the wiki says to, then switches to xtermium-nightly and back, and
# checks each runs (`help` isn't a command: it prints the usage and ends with 2, or 0 in builds since 2026-12-26). Run as root in a Debian,
# Ubuntu, Fedora or openSUSE container. REPO (default https://packages.xtermium.com) points it elsewhere.
set -eu
export DEBIAN_FRONTEND=noninteractive
R=${REPO:-https://packages.xtermium.com}
runs() { set +e; xtermium help > /dev/null 2>&1; e=$?; set -e; [ "$e" = 0 ] || [ "$e" = 2 ] || { echo "xtermium help ended with $e"; exit 1; }; echo "$1 runs"; }
if command -v apt-get > /dev/null; then
  apt-get -qq update && apt-get -qq install -y curl ca-certificates > /dev/null
  curl -fsSLo /usr/share/keyrings/xtermium.asc "$R/xtermium.asc"
  curl -fsSLo /etc/apt/sources.list.d/xtermium.sources "$R/xtermium.sources"
  apt-get -qq update
  for p in xtermium xtermium-nightly xtermium; do apt-get -qq install -y "$p" > /dev/null; runs "$(dpkg-query -W -f '${Package} ${Version}' "$p")"; done
elif command -v dnf > /dev/null; then
  curl -fsSLo /etc/yum.repos.d/xtermium.repo "$R/xtermium.repo"
  dnf -y -q install xtermium; runs "$(rpm -q xtermium)"
  dnf -y -q swap xtermium xtermium-nightly; runs "$(rpm -q xtermium-nightly)"
  dnf -y -q swap xtermium-nightly xtermium; runs "$(rpm -q xtermium)"
else
  zypper -n -q --gpg-auto-import-keys addrepo "$R/xtermium.repo"
  zypper -n -q --gpg-auto-import-keys install xtermium; runs "$(rpm -q xtermium)"
  zypper -n -q install --force-resolution xtermium-nightly; runs "$(rpm -q xtermium-nightly)"
fi
