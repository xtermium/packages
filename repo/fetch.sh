#!/bin/bash
# fetch.sh versions <dir>: writes the latest release's version and the nightly's build time to <dir>/versions.
# fetch.sh files <dir>: also downloads their .deb and .rpm there, each checked against the sha256 GitHub
# recorded on upload. Ends with 3 while GitHub hasn't finished publishing them (a file or its digest missing,
# or a file that changed while it downloaded). GH_TOKEN is optional (raises the API rate limit).
set -euo pipefail
what=$1 d=$2
mkdir -p "$d"
api() { curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/xtermium/xtermium/releases/$1"; }
rel=$(api latest)
night=$(api tags/nightly)
release=$(jq -r .tag_name <<<"$rel"); release=${release#v}
# The nightly's name takes its build time last, once its files are uploaded (nightly.yml).
nightly=$(jq -r .name <<<"$night" | sed -n 's/.*\([0-9]\{4\}\)-\([0-9][0-9]\)-\([0-9][0-9]\) \([0-9][0-9]\):\([0-9][0-9]\):\([0-9][0-9]\).*/\1\2\3.\4\5\6/p')
[ -n "$nightly" ] || { echo "the nightly build is being published"; exit 3; }
printf 'release=%s\nnightly=%s\n' "$release" "$nightly" > "$d/versions"
[ "$what" = files ] || exit 0

get() { # <release json> <file name>
  local url sum
  url=$(jq -r --arg n "$2" '.assets[] | select(.name == $n) | .browser_download_url' <<<"$1")
  sum=$(jq -r --arg n "$2" '.assets[] | select(.name == $n) | .digest // empty' <<<"$1" | sed -n 's/^sha256://p')
  [ -n "$url" ] && [ -n "$sum" ] || { echo "$2 is not published yet"; exit 3; }
  curl -fsSL -o "$d/$2" "$url"
  echo "$sum  $d/$2" | sha256sum -c --quiet || { echo "$2 changed while it downloaded"; exit 3; }
}
get "$rel" "xtermium_${release}_amd64.deb"
get "$rel" "xtermium-${release}-1.x86_64.rpm"
get "$night" xtermium_nightly_amd64.deb
get "$night" xtermium-nightly-1.x86_64.rpm
