#!/bin/bash
# Imports the repository's signing key from REPO_GPG_KEY, refuses any key but the one whose public half is
# repo/xtermium.asc, and leaves its passphrase (REPO_GPG_PASSPHRASE) with the agent, so the signatures
# deb.sh and rpm.sh make need no prompt.
set -euo pipefail
FPR=${FPR:-FFF77619E13FCF89CE73D163A4D5033C183A8F39}
export GNUPGHOME=${GNUPGHOME:-$HOME/.gnupg}
install -d -m 700 "$GNUPGHOME"
echo allow-preset-passphrase > "$GNUPGHOME/gpg-agent.conf"
printf '%s\n' "$REPO_GPG_KEY" | gpg --batch --quiet --import
gpg --batch --list-secret-keys "$FPR" > /dev/null 2>&1 || { echo "REPO_GPG_KEY is not the key $FPR"; exit 1; }
for g in $(gpg --batch --with-colons --with-keygrip --list-secret-keys "$FPR" | awk -F: '$1 == "grp" { print $10 }'); do
  printf '%s' "$REPO_GPG_PASSPHRASE" | "$(gpgconf --list-dirs libexecdir)/gpg-preset-passphrase" --preset "$g"
done
