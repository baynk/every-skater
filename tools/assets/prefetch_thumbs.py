#!/usr/bin/env python3
"""Warm the thumbnail cache for the library categories we are scouting (4 at a time)."""
import json, os, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = os.path.join(ROOT, "work/assets/thumbs")
UA = {"User-Agent": "asset-scout/1.0"}
jobs = []
cats = {'Paving Stones','Bricks','Concrete','Painted Bricks','Painted Plaster','Plaster','Granite','Terrazzo','Tiles','Asphalt','Road',
        'Painted Metal','Rust','Metal','Metal Plates','Diamond Plate','Corrugated Steel','Metal Walkway','Sheet Metal','Pipe','Roofing Tiles',
        'Planks','Wood Siding','Painted Wood','Chipboard','Fence','Gravel','Ground','Grass','Scattered Leaves','Moss','Bark','Leaf',
        'Surface Imperfections','Scratches','Smear','Rails','Grate','Rocks','Paint','Pathway','Plywood'}
for a in json.load(open(os.path.join(ROOT, "assets_src/_catalog/ambientcg/all.json"))):
    if (a['type'] == 'Material' and a['cat'] in cats) or a['type'] in ('Atlas', 'Decal'):
        u = a['img'].get('256-JPG-FFFFFF')
        if u: jobs.append((u, os.path.join(CACHE, 'acg', a['id'] + '.jpg')))
for t in ('textures', 'hdris', 'models'):
    d = json.load(open(os.path.join(ROOT, 'assets_src/_catalog/polyhaven/%s.json' % t)))
    for k, v in d.items():
        if t == 'textures' and v['category'].startswith(('Textiles', 'Organic', 'Plastic', 'Wood/Veneer', 'Ground & Terrain/Snow', 'Ground & Terrain/Regolith')): continue
        if t == 'hdris' and not ('sunrise' in v['attributes'].get('time_of_day', '') or 'sunset' in v['attributes'].get('time_of_day', '') or 'afternoon' in str(v['attributes']) or 'golden' in ' '.join(v.get('tags', []))): continue
        jobs.append((v['thumbnail_url'].replace('width=256&height=256', 'width=384&height=384'), os.path.join(CACHE, 'ph', k + '.webp')))
def get(j):
    u, p = j
    if os.path.exists(p) and os.path.getsize(p) > 200: return 0
    os.makedirs(os.path.dirname(p), exist_ok=True)
    for i in range(3):
        try:
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=40) as r: data = r.read()
            open(p, 'wb').write(data); time.sleep(0.1); return 1
        except Exception as e:
            time.sleep(1.5)
    print('fail', u, flush=True); return 0
print(len(jobs), 'jobs', flush=True)
with ThreadPoolExecutor(5) as ex:
    n = 0
    for i, r in enumerate(ex.map(get, jobs)):
        n += r
        if i % 200 == 0: print(i, n, flush=True)
print('done', n, flush=True)
