# Sourced by deb.sh and rpm.sh: the repository keeps the newest KEEP versions of each package, so every run
# starts from what it holds now (its files.txt) and adds the new build. A package already there is never
# made again: its file never changes under the same name.
KEEP=${KEEP:-3}
R=${REPO:-https://packages.xtermium.com}

# held <dir>: downloads the packages <dir> (deb or rpm) holds now into $out. A repository without a list yet
# holds nothing; any other failure stops the run rather than dropping the older versions.
held() {
  local code
  code=$(curl -sS -o "$out/files.txt" -w '%{http_code}' "$R/$1/files.txt")
  case $code in
    200) while read -r f; do [ -n "$f" ] && curl -fsSLo "$out/$f" "$R/$1/$f"; done < "$out/files.txt" ;;
    404) ;;
    *) echo "$R/$1/files.txt answered $code"; exit 1 ;;
  esac
  rm -f "$out/files.txt"
}

# prune <glob>: keeps the newest KEEP files matching <glob> in $out.
prune() {
  local f
  for f in $(cd "$out" && ls -1 $1 | sort -V | head -n "-$KEEP"); do rm -f "$out/$f"; done
}
