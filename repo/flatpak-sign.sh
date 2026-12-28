#!/bin/bash
# Finishes the repository flatpak.sh built in <out>/flatpak, with the key gpg.sh imported (a step after the build,
# so the key is never present while the recipe's sources run): signs the commits it added (listed in .built),
# keeps the newest 3 of each branch (kept.sh), makes the static deltas, signs the summary, and puts
# xtermium.flatpakrepo and the .flatpakref files of the branches the repository holds in <out>. The
# .flatpakrepo names as its default branch the first one that exists: `stable` only once a release has one.
# Does nothing when flatpak.sh left no repository.
set -euo pipefail
here=$(dirname "$0")
. "$here/kept.sh"
out=$1/flatpak
FPR=${FPR:-FFF77619E13FCF89CE73D163A4D5033C183A8F39}
APP=com.xtermium.XTermium
[ -d "$out" ] || { echo "nothing new for the Flatpak"; exit 0; }
while read -r b; do
  flatpak build-sign --gpg-sign="$FPR" "$out" "$APP" "$b"
done < "$out/.built"
rm -f "$out/.built"
# The newest KEEP commits of each branch stay (a ref's head and the KEEP-1 before it).
flatpak build-update-repo --gpg-sign="$FPR" --generate-static-deltas --prune --prune-depth=$((KEEP - 1)) \
  --title=xtermium "$out"
refs=$(ostree --repo="$out" refs)
default=nightly
grep -q "^app/$APP/x86_64/stable$" <<< "$refs" && { default=stable; cp "$here/xtermium.flatpakref" "$1/"; }
grep -q "^app/$APP/x86_64/nightly$" <<< "$refs" && cp "$here/xtermium-nightly.flatpakref" "$1/"
sed "s/^DefaultBranch=.*/DefaultBranch=$default/" "$here/xtermium.flatpakrepo" > "$1/xtermium.flatpakrepo"
exit 0
