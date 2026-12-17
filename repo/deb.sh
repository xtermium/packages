#!/bin/bash
# Builds the apt repository in <out>/deb from the .deb files fetch.sh put in <dl>: a flat repository (the
# packages, Packages, Release, InRelease side by side) with the release as xtermium and the nightly renamed
# xtermium-nightly, versioned <release>+nightly.<build time> so each night's build is newer than the last.
# Keeps the newest 3 of each (kept.sh). Signs with the key gpg.sh imported.
set -euo pipefail
. "$(dirname "$0")/kept.sh"
dl=$1 out=$2/deb
FPR=${FPR:-FFF77619E13FCF89CE73D163A4D5033C183A8F39}
. "$dl/versions"
mkdir -p "$out"
held deb
[ -e "$out/xtermium_${release}_amd64.deb" ] || cp "$dl/xtermium_${release}_amd64.deb" "$out/"

n=$out/xtermium-nightly_${nightly}_amd64.deb
if [ ! -e "$n" ]; then
t=$(mktemp -d)
dpkg-deb -R "$dl/xtermium_nightly_amd64.deb" "$t"
v=$(sed -n 's/^Version: //p' "$t/DEBIAN/control")+nightly.$nightly
sed -i -e 's/^Package: .*/Package: xtermium-nightly/' -e "s/^Version: .*/Version: $v/" "$t/DEBIAN/control"
# Either one is installed, never both: they hold the same files.
printf 'Provides: xtermium\nConflicts: xtermium\nReplaces: xtermium\n' >> "$t/DEBIAN/control"
dpkg-deb --root-owner-group -Zxz -b "$t" "$n" > /dev/null
rm -rf "$t"
fi
prune 'xtermium_*_amd64.deb'
prune 'xtermium-nightly_*_amd64.deb'

cd "$out"
ls -1 ./*.deb | sed 's|^\./||' > files.txt
apt-ftparchive packages . > Packages
gzip -9kf Packages
apt-ftparchive -o APT::FTPArchive::Release::Origin=xtermium -o APT::FTPArchive::Release::Label=xtermium \
  -o APT::FTPArchive::Release::Architectures=amd64 release . > ../Release
mv ../Release Release
gpg --batch --yes -u "$FPR" --clearsign -o InRelease Release
gpg --batch --yes -u "$FPR" -abs -o Release.gpg Release
