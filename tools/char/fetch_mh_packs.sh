#!/bin/zsh
# MakeHuman community asset packs (no account). Each in its own directory.
cd "$(dirname "$0")/../.."
B=https://files2.makehumancommunity.org/asset_packs
for f in makehuman_system_assets:cc0 skins02:cc0 shirts01:cc0 pants01:cc0 pants02:ccby shirts03:ccby shirts02:ccby shoes02:ccby shoes01:cc0 hats01:cc0 hats03:cc-by hair02:ccby hair03:ccby eyebrows01:cc0 eyelashes01:cc0; do
  p=${f%%:*}; s=${f##*:}
  tools/char/fetch.sh assets_src/characters/mh_$p $B/$p/${p}_$s.zip || echo "FAILED $p"
done
