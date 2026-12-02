#!/bin/zsh
# release.sh TAG BUNDLE [FILE ...]: a Release of the repository with the bundle of assets.lock (and files beside it, e.g. the app's zip).
set -e
TAG=$1; B=$2; shift 2
for f in $B "$@"; do [ $(stat -f %z $f) -lt 2147483648 ] || { echo "over 2 GiB: $f" >&2; exit 1 }; done
gh release view $TAG -R baynk/every-skater > /dev/null 2>&1 || gh release create $TAG -R baynk/every-skater --target main --title "$TAG" --notes "The big files of the game for this state of the repository (assets.lock), and the app. Get them with tools/get_assets.sh."
for f in $B "$@"; do gh release upload $TAG $f -R baynk/every-skater; done
gh release view $TAG -R baynk/every-skater --json assets --jq '.assets[] | "\(.name) \(.size)"'
