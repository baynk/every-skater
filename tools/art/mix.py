"""The bake's own parts (sky, bounced sun, lamps) put together anew with another look.json: no bake, no denoising, seconds.

  mix.py OUT [--look LOOK.json]        OUT/light/lm_*.bin, vol.bin, light.json, vol.json     then: LIGHT=OUT tools/art/dress_try.sh ... light

From what light.py (light/ab_*.npz) and the bake (bake/hi or bake/lo: PA, PB, PV, PL) left in the work folder. relight.py does the same for a bake whose parts are gone."""
import argparse
import json
import os
import shutil
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import light
import probes
from world import WORK


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--look", default=os.path.join(HERE, "look.json"))
    ap.add_argument("--bake", default=os.path.join(WORK, "bake", "hi"))
    a = ap.parse_args()
    look = json.load(open(a.look))
    o = os.path.join(a.out, "light")
    os.makedirs(o, exist_ok=True)
    g, _ = light.geo()
    for p in range(json.load(open(os.path.join(WORK, "light", "light.json")))["pages"]):
        z = np.load(os.path.join(WORK, "light", "ab_%d.npz" % p))
        k = None
        if look.get("rooms"):
            tx = light.texels(g, p, z["a"].shape[0])
            k = light.rooms_of(tx["P"], tx["N"], tx["ok"], look)
        light.combine(*[z[q].astype(np.float32) for q in "abl"], look, k).astype(np.float16).tofile(os.path.join(o, "lm_%d.bin" % p))
    if os.path.realpath(o) != os.path.realpath(os.path.join(WORK, "light")):       # into the work folder itself: it is there (copying it onto itself ended the program before the volume)
        shutil.copy(os.path.join(WORK, "light", "light.json"), o)
    probes.pack(a.bake, look, o)
    for k in ("geo", "look"):
        if not os.path.exists(os.path.join(a.out, k)) and os.path.exists(os.path.join(WORK, k)):
            os.symlink(os.path.abspath(os.path.join(WORK, k)), os.path.join(a.out, k))


if __name__ == "__main__":
    main()
