#!/usr/bin/env python3
"""Download every set in tex_picks.py into assets_src/textures/<slot>__<asset>/ with normalised map names.

usage: get_textures.py [--threads 3] [--only substring]
Maps written: albedo, normal (OpenGL), roughness, ao, height, metalness, opacity (whichever the source offers).
Zips are unpacked member by member into the set's own directory and then removed.  manifest.json records the source.
"""
import argparse, concurrent.futures as cf, datetime, io, json, os, re, sys, time, urllib.request, zipfile
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT + "/tools/assets")
from tex_picks import PICKS
UA = {"User-Agent": "asset-scout/1.0"}
OUT = ROOT + "/assets_src/textures"
PH = json.load(open(ROOT + "/assets_src/_catalog/polyhaven/textures.json"))
ACG = {x["id"]: x for x in json.load(open(ROOT + "/assets_src/_catalog/ambientcg/all.json"))}


def get(u, tries=4):
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=300) as r:
                return r.read()
        except Exception as e:
            err = e; time.sleep(2 + 3 * i)
    raise err


def save(p, b):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p + ".part", "wb").write(b); os.replace(p + ".part", p)


def ph_set(i, res, d):
    fp = f"{ROOT}/assets_src/_catalog/polyhaven/files/{i}.json"
    if not os.path.exists(fp): save(fp, get(f"https://api.polyhaven.com/files/{i}"))
    f = json.load(open(fp))
    maps = {}
    want = [("albedo", ["Diffuse", "diffuse", "col_1", "col_01", "coll1", "Color"], "jpg"), ("normal", ["nor_gl"], "jpg"), ("roughness", ["Rough", "rough"], "jpg"),
            ("ao", ["AO", "ao"], "jpg"), ("height", ["Displacement", "disp"], "png"), ("metalness", ["Metal", "metal"], "jpg"), ("opacity", ["Opacity", "mask", "Mask", "alpha"], "png")]
    for name, keys, ext in want:
        k = next((k for k in keys if k in f), None)
        if not k: continue
        e = f[k].get(res, {}).get(ext) or f[k].get(res, {}).get("jpg") or f[k].get(res, {}).get("png")
        if not e: continue
        x = e["url"].rsplit(".", 1)[1]
        p = f"{d}/{i}_{name}_{res}.{x}"
        if not os.path.exists(p): save(p, get(e["url"])); time.sleep(0.15)
        maps[name] = os.path.basename(p)
    if "arm" in f and not ("ao" in maps and "roughness" in maps):
        e = f["arm"][res]["jpg"]; p = f"{d}/{i}_arm_{res}.jpg"
        if not os.path.exists(p): save(p, get(e["url"]))
        maps["arm"] = os.path.basename(p)
    m = PH[i]
    dim = m.get("dimensions")
    return dict(source="Poly Haven", page=f"https://polyhaven.com/a/{i}", author=", ".join(m.get("authors", {})), licence="CC0 1.0", size_m=[round(x / 1000, 2) for x in dim] if dim else None, maps=maps, name=m.get("name"))


NAMES = [("NormalGL", "normal"), ("Color", "albedo"), ("Roughness", "roughness"), ("AmbientOcclusion", "ao"), ("Displacement", "height"), ("Metalness", "metalness"), ("Opacity", "opacity"), ("Emission", "emission"), ("Scattering", "scattering")]


def acg_set(i, res, d):
    a = ACG[i]
    key = f"{res.upper()}-JPG:zip"
    if key not in a["downloads"]: key = next(k for k in a["downloads"] if k.startswith(res.upper()))
    fn = a["downloads"][key][0]
    maps = {}
    z = zipfile.ZipFile(io.BytesIO(get(f"https://ambientcg.com/get?file={fn}")))
    extra = []
    for n in z.namelist():
        b = os.path.basename(n)
        if not re.fullmatch(r"[A-Za-z0-9_.-]+", b) or b.startswith("."): continue
        if b.lower().endswith((".jpg", ".png")) and "NormalDX" not in b:
            hit = next((v for k, v in NAMES if k in b), None)
            if not hit: extra.append(b); continue
            p = f"{d}/{i}_{hit}_{res}.{b.rsplit('.', 1)[1].lower()}"
            save(p, z.read(n)); maps[hit] = os.path.basename(p)
    dim = a.get("dim") or []
    return dict(source="ambientCG", page=f"https://ambientcg.com/view?id={i}", author="Lennart Demes (ambientCG)", licence="CC0 1.0", size_m=[round(x / 100, 2) for x in dim[:2]] if dim and dim[0] else None, maps=maps, method=a["method"], name=i, skipped=extra)


def job(t):
    slot, ref, res, role, note = t
    src, i = ref.split(":")
    d = f"{OUT}/{slot}__{i}"
    mf = f"{d}/manifest.json"
    if os.path.exists(mf): return f"have {slot}__{i}"
    os.makedirs(d, exist_ok=True)
    try:
        m = (ph_set if src == "ph" else acg_set)(i, res, d)
        m.update(slot=slot, role=role, note=note, res=res, id=i, date=datetime.date.today().isoformat())
        save(mf, json.dumps(m, indent=1).encode())
        mb = sum(os.path.getsize(f"{d}/{x}") for x in os.listdir(d)) / 1e6
        return f"ok {slot}__{i} {mb:.1f} MB {sorted(m['maps'])}"
    except Exception as e:
        return f"FAIL {slot}__{i} {e!r}"


if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("--threads", type=int, default=3); ap.add_argument("--only", default="")
    a = ap.parse_args()
    P = [p for p in PICKS if a.only in p[0] + "__" + p[1]]
    with cf.ThreadPoolExecutor(a.threads) as ex:
        for r in ex.map(job, P): print(r, flush=True)
