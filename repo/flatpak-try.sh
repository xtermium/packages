#!/bin/sh
# Installs xtermium from the Flatpak repository as the wiki says to (the .flatpakref of each branch the
# repository offers, which also adds Flathub for the runtime), checks it runs (`help` prints the usage and ends
# with 0, or 2 in builds from before 2026-12-26), updates, and removes it. Run as root in a Debian container
# started with --privileged. REPO (default https://packages.xtermium.com) points it elsewhere.
set -eu
export DEBIAN_FRONTEND=noninteractive
R=${REPO:-https://packages.xtermium.com}
apt-get -qq update && apt-get -qq install -y flatpak curl ca-certificates > /dev/null
found=0
for f in xtermium.flatpakref xtermium-nightly.flatpakref; do
  b=$(sed -n 's/^Branch=//p' "$(curl -fsSLo "/tmp/$f" "$R/$f" && echo "/tmp/$f")") || { echo "$f is not published"; continue; }
  found=1
  flatpak install -y --noninteractive "/tmp/$f"
  set +e; flatpak run com.xtermium.XTermium//"$b" help > /dev/null 2>&1; e=$?; set -e
  [ "$e" = 0 ] || [ "$e" = 2 ] || { echo "xtermium $b: help ended with $e"; exit 1; }
  echo "$b runs: $(flatpak info com.xtermium.XTermium//"$b" | sed -n 's/^ *Commit: *//p')"
  flatpak update -y --noninteractive com.xtermium.XTermium//"$b"
  flatpak uninstall -y --noninteractive com.xtermium.XTermium//"$b"
done
[ "$found" = 1 ] || { echo "the repository offers no .flatpakref"; exit 1; }
