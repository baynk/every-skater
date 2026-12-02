#!/usr/bin/env python3
"""Download the Poly Haven model picks as single .glb files in assets_src/models/<id>/ (glTF + textures packed)."""
import concurrent.futures as cf, datetime, json, os, shutil, sys, time, urllib.request
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/assets")
from model_picks import PICKS
import glb_tools
M = json.load(open(ROOT + "/assets_src/_catalog/polyhaven/models.json"))
OUT = ROOT + "/assets_src/models"
UA = {"User-Agent": "asset-scout/1.0"}


def get(u, tries=4):
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=180) as r: return r.read()
        except Exception as e:
            err = e; time.sleep(2 + 2 * i)
    raise err


def job(t):
    grp, i, res = t
    d = f"{OUT}/{i}"; mf = f"{d}/manifest.json"
    if os.path.exists(mf): return f"have {i}"
    try:
        f = json.load(open(f"{ROOT}/assets_src/_catalog/polyhaven/files/{i}.json"))
        r = res if res in f["gltf"] else sorted(f["gltf"])[0]
        e = f["gltf"][r]["gltf"]
        src = f"{d}/src"; os.makedirs(src, exist_ok=True)
        gp = f"{src}/{i}.gltf"; open(gp, "wb").write(get(e["url"]))
        for rel, x in e["include"].items():
            p = os.path.normpath(os.path.join(src, rel)); assert p.startswith(src)
            os.makedirs(os.path.dirname(p), exist_ok=True); open(p, "wb").write(get(x["url"])); time.sleep(0.1)
        glb = f"{d}/{i}_{r}.glb"
        glb_tools.pack(gp, glb); shutil.rmtree(src)
        s = glb_tools.stats(glb); m = M[i]
        man = dict(id=i, name=m.get("name"), group=grp, source="Poly Haven", page=f"https://polyhaven.com/a/{i}", author=", ".join(m.get("authors", {})), licence="CC0 1.0", res=r, file=os.path.basename(glb), date=datetime.date.today().isoformat(), polycount_api=m.get("polycount"), dims_mm=m.get("dimensions"), **s)
        json.dump(man, open(mf, "w"), indent=1)
        return f"ok {i} {s['tris_placed']} tris {s['mb']} MB"
    except Exception as ex:
        return f"FAIL {i} {ex!r}"


if __name__ == "__main__":
    with cf.ThreadPoolExecutor(3) as ex:
        for r in ex.map(job, PICKS): print(r, flush=True)
