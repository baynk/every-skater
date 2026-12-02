#!/bin/zsh
# Everything tools/char/build_hero.sh needs, from public addresses, no account. Skips what is already here.
# Licences: research/sources_characters.md.
set -e
cd "${0:A:h}/../.."
C=assets_src/characters
have() { [[ -s "$1" ]] && echo "have $1"; }

# Body: MPFB 2.0.18 (GPL-3 add-on; what it makes is ours) installed into this project's own Blender folder
have $C/mpfb/add-on-mpfb-v2.0.18.zip || tools/char/fetch.sh $C/mpfb "https://extensions.blender.org/download/sha256:c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad/add-on-mpfb-v2.0.18.zip?repository=%2Fapi%2Fv1%2Fextensions%2F&blender_version_min=4.2.0" add-on-mpfb-v2.0.18.zip
export BLENDER_USER_RESOURCES="$PWD/work/blender_user"
[[ -d work/blender_user/extensions ]] && echo "have MPFB in work/blender_user" || blender -b --factory-startup --command extension install-file -r user_default -e $C/mpfb/add-on-mpfb-v2.0.18.zip

# Skin: MakeHuman system assets and skins02 (CC0)
B=https://files2.makehumancommunity.org/asset_packs
have $C/mh_data/skins/young_african_male/young_african_male.mhmat || {
  tools/char/fetch.sh $C/mh_makehuman_system_assets $B/makehuman_system_assets/makehuman_system_assets_cc0.zip
  mkdir -p $C/mh_data; unzip -q -n $C/mh_makehuman_system_assets/makehuman_system_assets_cc0.zip -d $C/mh_data
}
[[ -d $C/mh_data/skins/mindfront_skin_male_african_middleage ]] && echo "have skins02" || {
  tools/char/fetch.sh $C/mh_skins02 $B/skins02/skins02_cc0.zip
  mkdir -p $C/mh_data; unzip -q -n $C/mh_skins02/skins02_cc0.zip -d $C/mh_data
}

# Head: Microsoft Rocketbox (MIT)
have $C/rocketbox/Male_Adult_04/Export/Male_Adult_04.fbx || .venv/bin/python -I tools/char/fetch_rocketbox.py $C/rocketbox Male_Adult_04

# Beanie and shoe: scans by arkify and inciprocal.com (CC-BY 4.0), from the Objaverse mirror of Sketchfab
O=https://huggingface.co/datasets/allenai/objaverse/resolve/main
for e in beanie_grey_arkify:glbs/000-051/71b55cf7cb4c48f29e170b95b7e7bce0.glb shoe_ecco_inciprocal:glbs/000-082/3f35498630084bcf83add23a2fec3063.glb; do
  n=${e%%:*}; have $C/objaverse/$n/$n.glb || tools/char/fetch.sh $C/objaverse/$n $O/${e#*:} $n.glb
done

# Sky for the test renders: Poly Haven (CC0)
have $C/polyhaven_hdri/autumn_park_2k.hdr || tools/char/fetch.sh $C/polyhaven_hdri https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/autumn_park_2k.hdr
