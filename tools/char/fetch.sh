#!/bin/zsh
# fetch.sh DEST_DIR URL [FILENAME]
# Downloads one public file (no account) into its own directory, with resume and
# a sha256 recorded beside it. Unzips nothing.
set -e
dest="$1"; url="$2"; name="${3:-${url:t}}"
name="${name%%\?*}"
mkdir -p "$dest"
if [[ -s "$dest/$name" && -s "$dest/$name.sha256" ]]; then
  echo "have $dest/$name"; exit 0
fi
curl -L --fail --retry 5 --retry-delay 3 -C - -sS -A "asset-fetch/1.0" -o "$dest/$name" "$url"
(cd "$dest" && shasum -a 256 "$name" > "$name.sha256")
echo "$url" > "$dest/$name.url"
echo "got $dest/$name $(stat -f %z "$dest/$name")"
