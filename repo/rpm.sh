#!/bin/bash
# Builds the dnf (and zypper) repository in <out>/rpm from the .rpm files fetch.sh put in <dl>: the release
# as xtermium, the nightly renamed xtermium-nightly with its build time as the release number, so each
# night's build is newer than the last. Signs every package and the metadata with the key gpg.sh imported.
set -euo pipefail
dl=$1 out=$2/rpm
FPR=${FPR:-FFF77619E13FCF89CE73D163A4D5033C183A8F39}
. "$dl/versions"
mkdir -p "$out"
cp "$dl/xtermium-${release}-1.x86_64.rpm" "$out/"

t=$(mktemp -d)
# Either one is installed, never both: they hold the same files.
printf '#!/bin/sh\nsed "s/^Name:.*/Name: xtermium-nightly/"\necho "Conflicts: xtermium"\n' > "$t/name"
# The release's own provides (xtermium = <its version>) would claim to be it: provide the bare name only.
printf '#!/bin/sh\ngrep -v xtermium || true\necho "Provides: xtermium"\n' > "$t/provides"
chmod +x "$t/name" "$t/provides"
rpmrebuild --package --notest-install --directory="$t" --release="$nightly" \
  --change-spec-preamble="$t/name" --change-spec-provides="$t/provides" \
  "$dl/xtermium-nightly-1.x86_64.rpm" > /dev/null
mv "$t"/*/xtermium-nightly-*.rpm "$out/"
rm -rf "$t"

rpmsign --addsign --define "_gpg_name $FPR" "$out"/*.rpm > /dev/null
createrepo_c --quiet "$out"
gpg --batch --yes -u "$FPR" -ab "$out/repodata/repomd.xml"
