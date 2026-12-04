#!/bin/sh
# Copies the addon into the game's AddOns folder for a test in game: the .toc and the files it lists
# (the one list of the addon's files), plus LICENSE and README.md. The installed .toc only gets the build
# as SemVer build metadata, `## Version: X.Y.Z+<commit>` (`.dirty` when tracked files differ from it),
# so the game's addon list tells which build runs; the repository's .toc is unchanged. Files already in
# the folder are overwritten, never deleted (the game loads only the files the .toc lists).
# The AddOns folder: the argument, else the environment's FQP_ADDONS, else .env.local's, else .env's.
# The .env files are read, never run: only their FQP_ADDONS= line.
# usage: tools/install.sh [AddOns folder]
cd "$(dirname "$0")/.." || exit 1

# The last value of KEY in FILE, quotes and carriage returns removed; nothing when the file is absent.
setting() {
  [ -f "$2" ] || return 0
  sed -n "s/^$1=//p" "$2" | tr -d '\r' | tail -n 1 | sed -E "s/^\"(.*)\"$/\1/; s/^'(.*)'$/\1/"
}

dir=${1:-${FQP_ADDONS:-$(setting FQP_ADDONS .env.local)}}
dir=${dir:-$(setting FQP_ADDONS .env)}
if [ ! -d "$dir" ]; then
  echo "AddOns folder not found: $dir; set FQP_ADDONS in .env.local" >&2
  exit 1
fi
dest="$dir/ForeverQuestPlanner"
if [ -L "$dest" ] || [ -e "$dest/.git" ]; then
  echo "$dest is a link or a Git working copy: not overwritten" >&2
  exit 1
fi

for f in $(grep -v '^#' ForeverQuestPlanner.toc | grep '\.lua' | tr '\\' '/' | tr -d '\r') LICENSE README.md; do
  mkdir -p "$dest/$(dirname "$f")" && cp "$f" "$dest/$f" || exit 1
done

sha=$(git rev-parse --short HEAD) || exit 1
git diff --quiet HEAD -- . || sha="$sha.dirty"
sed -E "s/^(## Version: [^+[:space:]]+)[^[:space:]]*/\1+$sha/" ForeverQuestPlanner.toc \
  > "$dest/ForeverQuestPlanner.toc" || exit 1
version=$(sed -n 's/^## Version: //p' "$dest/ForeverQuestPlanner.toc" | tr -d '\r')
echo "Installed $version into $dest: restart the client if the .toc or the file list changed, /reload otherwise."
