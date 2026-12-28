#!/bin/bash
# Builds the Flatpak repository in <out>/flatpak from the .deb files fetch.sh put in <dl>: branch stable is
# the release's .deb, branch nightly the nightly's (version <release>+nightly.<build time>), each repackaged
# by flatpak/com.xtermium.XTermium.yml. Starts from the repository as published (an OSTree repository needs the
# older commits to keep its history), adds a commit per branch that has a new version, keeps the newest 3 of
# each (kept.sh), makes static deltas and signs commits and summary with the key gpg.sh imported. Also puts
# xtermium.flatpakrepo and the .flatpakref files of the branches the repository holds in <out>.
# A build whose binary does not know the Flatpak (it lacks the app id) is skipped with a notice, unless
# FLATPAK_FORCE=1. Leaves <out>/flatpak out when there is nothing new. Needs flatpak, flatpak-builder, ostree,
# dpkg and the Flathub remote's runtime (installed here), run as root in a privileged container.
set -euo pipefail
here=$(dirname "$0")
. "$here/kept.sh"
dl=$1 out=$2/flatpak
FPR=${FPR:-FFF77619E13FCF89CE73D163A4D5033C183A8F39}
APP=com.xtermium.XTermium
. "$dl/versions"

# The repository files name the key: it has to be the one that signs.
key=$(gpg --dearmor < "$here/xtermium.asc" | base64 -w0)
for f in "$here"/xtermium*.flatpak{repo,ref}; do
  [ "$(sed -n 's/^GPGKey=//p' "$f")" = "$key" ] || { echo "$f does not hold the key of xtermium.asc"; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
ostree --repo="$out" init --mode=archive-z2
# What the repository holds now. One without a config yet holds nothing; any other failure stops the run
# rather than dropping the older versions.
code=$(curl -sS -o /dev/null -w '%{http_code}' "$R/flatpak/config")
case $code in
  200)
    ostree --repo="$out" remote add --no-gpg-verify held "$R/flatpak"
    ostree --repo="$out" pull --mirror --depth=-1 held
    ostree --repo="$out" remote delete held ;;
  404) ;;
  *) echo "$R/flatpak/config answered $code"; exit 1 ;;
esac
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

built=0
# build <branch> <deb> <version>
build() {
  local b=$1 deb=$2 v=$3 w=$work/$1 ref=app/$APP/x86_64/$1
  # The commit that is there already says its version in its subject: a build is never made twice.
  if ostree --repo="$out" log "$ref" 2> /dev/null | grep -qx "    xtermium $v"; then echo "$b $v is published"; return; fi
  mkdir -p "$w/root"
  dpkg-deb -x "$deb" "$w/root"
  if [ "${FLATPAK_FORCE:-}" != 1 ] && ! grep -qaF "$APP" "$w/root/usr/bin/xtermium"; then
    echo "::notice::$b $v does not know the Flatpak yet (no $APP in its binary): not published."
    return
  fi
  cp "$here"/flatpak/"$APP".{yml,desktop} "$w/"
  cp -r "$here/flatpak/shared-modules" "$w/"
  sed -e "s/@VERSION@/$v/" -e "s/@DATE@/$(date -u +%F)/" "$here/flatpak/$APP.metainfo.xml" > "$w/$APP.metainfo.xml"
  flatpak-builder --user --disable-rofiles-fuse --force-clean --install-deps-from=flathub \
    --state-dir="$work/state" --default-branch="$b" --repo="$out" --gpg-sign="$FPR" \
    --subject="xtermium $v" "$w/build" "$w/$APP.yml"
  built=1
  rm -rf "$w"
}
build stable "$dl/xtermium_${release}_amd64.deb" "$release"
build nightly "$dl/xtermium_nightly_amd64.deb" "$(dpkg-deb -f "$dl/xtermium_nightly_amd64.deb" Version)+nightly.$nightly"

[ "$built" = 1 ] || { rm -rf "$out"; echo "nothing new for the Flatpak"; exit 0; }
# The newest KEEP commits of each branch stay (a ref's head and the KEEP-1 before it).
flatpak build-update-repo --gpg-sign="$FPR" --generate-static-deltas --prune --prune-depth=$((KEEP - 1)) \
  --title=xtermium "$out"
cp "$here/xtermium.flatpakrepo" "$2/"
ostree --repo="$out" refs | grep -q "^app/$APP/x86_64/stable$" && cp "$here/xtermium.flatpakref" "$2/"
ostree --repo="$out" refs | grep -q "^app/$APP/x86_64/nightly$" && cp "$here/xtermium-nightly.flatpakref" "$2/"
exit 0
