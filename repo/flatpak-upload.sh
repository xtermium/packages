#!/bin/bash
# Uploads the Flatpak repository flatpak.sh made in <dir>/flatpak to <bucket>/flatpak (default bucket
# s3://xtermium-packages), with AWS_* set for R2. Touches that prefix and the .flatpakrepo and .flatpakref files
# at the bucket's root, nothing else (the apt and dnf syncs in repo.yml leave those alone in turn).
# A client reading while this runs must always find what the summary it read names: objects and summary parts
# first (each is named by what it holds, so it never changes: immutable), then the files that change, the summary
# and its signature last, then what the new summary no longer names.
# A delta is named by its commits, not by what it holds: every run makes them all again, with the time in their
# superblock, at the same size. So each is copied whatever its size (on 2027-01-01 the release's stayed the old
# one under a new summary, and nobody could install it), the superblocks just before the summary that names their
# checksums. A client between those two gets "Invalid checksum for static delta" for these few seconds.
set -euo pipefail
d=$(cd "$1" && pwd) root=${2:-s3://xtermium-packages}
b=$root/flatpak
imm='public, max-age=31536000, immutable'
cd "$d/flatpak"
mkdir -p objects deltas summaries delta-indexes refs  # a repository without deltas has no such folder

for p in objects summaries; do
  aws s3 sync "$p" "$b/$p" --only-show-errors --size-only --cache-control "$imm"
done
# Changing files are copied one by one: sync would skip one whose size is the same (a ref always is).
put() { aws s3 cp "$1" "$b/$1" --only-show-errors --cache-control no-cache; }
find . -type f \( -path './delta-indexes/*' -o -path './refs/*' \) | sed 's|^\./||' | while read -r f; do put "$f"; done
put config
aws s3 cp deltas "$b/deltas" --recursive --exclude '*/superblock' --only-show-errors --cache-control no-cache
aws s3 cp deltas "$b/deltas" --recursive --exclude '*' --include '*/superblock' --only-show-errors --cache-control no-cache
for f in summary summary.sig summary.idx summary.idx.sig; do put "$f"; done
for f in "$d"/*.flatpakre*; do aws s3 cp "$f" "$root/" --only-show-errors --cache-control no-cache; done

# Gone from the repository: pruned commits' objects and deltas.
for p in objects deltas summaries; do
  aws s3 sync "$p" "$b/$p" --only-show-errors --size-only --delete --cache-control "$imm"
done
aws s3 sync delta-indexes "$b/delta-indexes" --only-show-errors --delete --cache-control no-cache
