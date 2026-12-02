"""Where the small models stand: street lamps on the level's lamp posts, pendants from the roof, weeds and grass by rule.

Writes work/art/geo/props_models.npz and .json (meshes by level of detail; groups of instances by 24 m square)."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ivy import fbm, vn
from land import Land
from survey import Survey
from world import LEVEL, WORK

CELL = 24.0
UP = np.array([0, 1.0, 0])


class Props:
    def __init__(self):
        self.s = Survey()
        self.rng = np.random.default_rng(11)
        self.items = {}                                           # mesh -> list of xforms
        self.meta = json.load(open(os.path.join(LEVEL, "meta.json")))
        self.rooms = [np.array(v["box"], float) for v in self.meta.get("volumes", [])]
        self.models = {}
        d = os.path.join(WORK, "geo", "lod")
        for f in sorted(os.listdir(d)):
            if f.endswith(".npz"):
                self.models[f[:-4]] = np.load(os.path.join(d, f))
        v = self.s.V[self.s.T[self.s.zone != self.s.zones.index("bounds")]].reshape(-1, 3) if "bounds" in self.s.zones else self.s.V
        self.mid = (v.min(0) + v.max(0)) / 2

    def put(self, mesh, p, a=0.0, s=1.0, n=None, sy=None):
        ca, sa = np.cos(a), np.sin(a)
        B = np.array([[ca, 0, sa], [0, 1, 0], [-sa, 0, ca]])
        if n is not None:                                         # lean to the ground's slope
            n = np.asarray(n, float)
            x = B[:, 0] - n * (B[:, 0] @ n)
            x /= np.linalg.norm(x)
            z = np.cross(x, n)
            B = np.column_stack([x, n, z])
        B = B * np.array([s, sy or s, s])
        self.items.setdefault(mesh, []).append(np.concatenate([B.reshape(-1), np.asarray(p, float)]))

    def outdoors(self, p):
        return not any(np.all(p > b[0]) and np.all(p < b[1]) for b in self.rooms)

    # ---- rules
    def lamps(self):
        z = self.models.get("street_lamp_iron")
        if z is None:
            return
        V = np.vstack([z[k] for k in z.files if k.endswith("|V")])
        foot = V[V[:, 1] < 0.3]                                   # the model's origin is under its arm, not in its post
        off = (foot.min(0) + foot.max(0)) / 2 * [1, 0, 1]
        for l in self.s.info["info"]["lamps"]:
            # the arms along the longer way, square to the nearest wall or kerb: taken from the level's grid
            k = l["h"] / V[:, 1].max()
            self.put("street_lamp_iron_0", np.asarray(l["pos"]) - off * k, 0.0, k)
        d = os.path.join(WORK, "geo", "dress.json")
        if os.path.exists(d):
            for p in json.load(open(d)).get("lamps", []):
                self.put("hanging_industrial_lamp_0", p, float(self.rng.uniform(0, 6.28)))

    def feet(self):
        """Weeds where walls meet paving."""
        s, rng = self.s, self.rng
        weeds = ["weed_plant_02_0", "weed_plant_02_1", "weed_plant_02_2", "dandelion_01_2", "dandelion_01_3", "dandelion_01_4"]
        grass = ["grass_medium_02_0", "grass_tufts_dry_3", "grass_tufts_dry_4", "grass_medium_02_1"]
        floor = {"brick_paving", "brick_sett", "conc_slab", "conc_worn", "granite", "conc_smooth", "gravel", "stone_wall", "conc_pale", "granite_ashlar"}
        n = 0
        for w in s.walls(min_len=1.5, min_h=0.9, min_area=1.4):
            if w["slot"] in ("steel_dark", "steel_brown", "machine_green", "plaster", "tile_cream", "tile_green", "marble"):
                continue
            us = np.arange(w["u0"] + 0.1, w["u1"] - 0.1, 0.17)
            if len(us) == 0:
                continue
            q = np.column_stack([us, np.full(len(us), w["o"])])
            c = fbm(q + w["o"], 0.22, 5)
            on = rng.random(len(us)) < np.clip((c - 0.46) / 0.22, 0, 1) * 0.75
            us = us[on] + rng.normal(0, 0.05, on.sum())
            if not len(us):
                continue
            d = rng.uniform(0.02, 0.10, len(us))
            P = np.array([s.on(w, u, w["y0"] + 0.9, 0.03 + x) for u, x in zip(us, d)])
            P[:, 1] = np.minimum(w["y1"] - 0.05, w["y0"] + 3.0)
            # from just above the foot: cast from 1.2 m over the lowest ground in front
            t, i = s.R.cast(P, (0, -1, 0), 8)
            f = s.flat(w, us, np.where(i >= 0, P[:, 1] - t + 0.12, 0), 0.4, 0.03)
            for k in range(len(us)):
                if i[k] < 0 or not f[k] or s.N[i[k], 1] < 0.95 or s.slots[s.slot[i[k]]] not in floor:
                    continue
                g = P[k] - UP * t[k]
                if not self.outdoors(g + UP * 0.5):
                    continue
                if rng.random() < 0.55:
                    m, sc = weeds[rng.integers(len(weeds))], rng.uniform(0.6, 1.1)
                else:
                    m, sc = grass[rng.integers(len(grass))], rng.uniform(0.45, 0.95)
                self.put(m, g - UP * 0.004, float(rng.uniform(0, 6.28)), float(sc))
                n += 1
        print("wall feet", n)

    def beds(self):
        """Planter beds and other soil."""
        s, rng = self.s, self.rng
        n = 0
        for slot, per, what in (("leaves", 5.0, [("grass_tufts_dry_0", 2.2), ("grass_tufts_dry_1", 2), ("grass_tufts_dry_2", 2), ("grass_medium_02_1", 2), ("grass_medium_02_2", 1.5), ("fern_02_2", 0.7), ("fern_02_3", 0.9), ("nettle_plant_4", 1.5),
                                               ("nettle_plant_5", 1.2), ("weed_plant_02_0", 2), ("dandelion_01_2", 1.5)]),
                                ("grass", 3.0, [("grass_tufts_dry_5", 1), ("grass_tufts_dry_7", 2), ("grass_dry_patches_0", 1), ("grass_tufts_dry_0", 2)])):
            if slot not in s.slots:
                continue
            idx = np.flatnonzero((s.slot == s.slots.index(slot)) & (s.N[:, 1] > 0.8))
            if not len(idx):
                continue
            A = s.A[idx]
            k = int(min(A.sum() * per, 6000))
            t = rng.choice(idx, k, p=A / A.sum())
            r1, r2 = np.sqrt(rng.random(k)), rng.random(k)
            v = s.V[s.T[t]]
            P = v[:, 0] * (1 - r1)[:, None] + v[:, 1] * (r1 * (1 - r2))[:, None] + v[:, 2] * (r1 * r2)[:, None]
            c = fbm(P[:, [0, 2]], 0.5, 8)
            on = rng.random(k) < np.clip((c - 0.36) / 0.25, 0.04, 1)
            names = [a for a, _ in what]
            pr = np.array([b for _, b in what])
            for p in P[on]:
                # nothing may hang over the rim: keep off what stands beside
                self.put(names[rng.choice(len(names), p=pr / pr.sum())], p - UP * 0.01, float(rng.uniform(0, 6.28)), float(rng.uniform(0.7, 1.2)))
                n += 1
        print("beds", n)

    def joints(self):
        """Tufts in paving joints, away from the lines people ride: in the quiet patches of a noise field."""
        s, rng = self.s, self.rng
        n = 0
        lo, hi = np.array([-51.0, -57.0]), np.array([67.0, 37.0])
        busy = None
        f = os.path.join(WORK, "out", "traffic.json")
        if os.path.exists(f):
            import cv2
            q = json.load(open(f))
            box = [q["x"], q["z"], q["sx"], q["sz"]]
            im = cv2.imread(os.path.join(WORK, "out", "traffic.png"), cv2.IMREAD_GRAYSCALE)
            busy = lambda x, z: im[int(np.clip((z - box[1]) / box[3] * im.shape[0], 0, im.shape[0] - 1)), int(np.clip((x - box[0]) / box[2] * im.shape[1], 0, im.shape[1] - 1))] / 255.0
        for _ in range(60000):
            if n > 900:
                break
            x, z = rng.uniform(lo[0], hi[0]), rng.uniform(lo[1], hi[1])
            q = np.array([[x, z]])
            if fbm(q, 0.10, 14)[0] < 0.60 or fbm(q, 0.7, 15)[0] < 0.50:
                continue
            t, i = s.R.cast([[x, 12.4, z]], (0, -1, 0), 20)
            if i[0] < 0 or s.N[i[0], 1] < 0.999 or s.slots[s.slot[i[0]]] not in ("brick_paving", "brick_sett"):
                continue
            p = np.array([x, 12.4 - t[0], z])
            if not self.outdoors(p + UP * 0.5) or (busy is not None and busy(x, z) > 0.12):
                continue
            self.put(["dandelion_01_2", "dandelion_01_3", "dandelion_01_4", "grass_tufts_dry_4", "grass_medium_02_0"][rng.integers(5)], p - UP * 0.004, float(rng.uniform(0, 6.28)), float(rng.uniform(0.3, 0.6)))
            n += 1
        print("joints", n)

    def slab_joints(self):
        """Weeds in the joints of concrete slabs where hardly anybody rides: in companies, one joint of six or so."""
        s, rng = self.s, self.rng
        size = {"conc_slab": 3.0, "conc_worn": 3.6}                # panel_size in materials.gd
        UV = np.load(os.path.join(WORK, "geo", "world.npz"))["UV"].astype(float)
        busy = None
        f = os.path.join(WORK, "out", "traffic.json")
        if os.path.exists(f):
            import cv2
            tq = json.load(open(f))
            im = cv2.imread(os.path.join(WORK, "out", "traffic.png"), cv2.IMREAD_GRAYSCALE)
            busy = lambda x, z: im[np.clip(((z - tq["z"]) / tq["sz"] * im.shape[0]).astype(int), 0, im.shape[0] - 1), np.clip(((x - tq["x"]) / tq["sx"] * im.shape[1]).astype(int), 0, im.shape[1] - 1)] / 255.0
        k = 260000
        O = np.column_stack([rng.uniform(-51, 67, k), np.full(k, 12.4), rng.uniform(-57, 37, k)])
        t, i = s.R.cast(O, np.tile([0, -1.0, 0], (k, 1)), 20)
        P = O - UP * t[:, None]
        ok = (i >= 0) & (s.N[np.maximum(i, 0), 1] > 0.9995)
        for slot, w in size.items():
            if slot not in s.slots:
                continue
            j = np.flatnonzero(ok & (s.slot[np.maximum(i, 0)] == s.slots.index(slot)))
            tri = s.T[i[j]]
            A, B, C = (s.V[tri[:, c]][:, [0, 2]] for c in range(3))
            d = (B[:, 0] - A[:, 0]) * (C[:, 1] - A[:, 1]) - (C[:, 0] - A[:, 0]) * (B[:, 1] - A[:, 1])
            x = P[j][:, [0, 2]] - A
            u = (x[:, 0] * (C[:, 1] - A[:, 1]) - x[:, 1] * (C[:, 0] - A[:, 0])) / d
            v = (x[:, 1] * (B[:, 0] - A[:, 0]) - x[:, 0] * (B[:, 1] - A[:, 1])) / d
            uv = UV[tri[:, 0]] * (1 - u - v)[:, None] + UV[tri[:, 1]] * u[:, None] + UV[tri[:, 2]] * v[:, None]
            g = uv / w
            near = np.abs(g - np.round(g)) * w
            on = near.min(1) < 0.035
            # whole joints have them or have not
            ax = np.argmin(near, 1)
            ids = np.column_stack([ax, np.round(np.where(ax == 0, g[:, 0], g[:, 1])), np.floor(np.where(ax == 0, g[:, 1], g[:, 0]))]).astype(int)
            h = np.array([(a * 7919 + b * 104729 + c * 1299709) % 997 / 997.0 for a, b, c in ids])
            on &= h < 0.20
            c = fbm(P[j][:, [0, 2]], 0.8, 17)
            on &= c > 0.42
            if busy is not None:
                on &= busy(P[j][:, 0], P[j][:, 2]) < 0.16
            n = 0
            for q in P[j][on]:
                if n > 700 or not self.outdoors(q + UP * 0.5):
                    continue
                m = ["dandelion_01_2", "dandelion_01_3", "dandelion_01_4", "weed_plant_02_0", "weed_plant_02_1", "grass_tufts_dry_4", "grass_medium_02_0", "grass_medium_02_1"][rng.integers(8)]
                self.put(m, q - UP * 0.004, float(rng.uniform(0, 6.28)), float(rng.uniform(0.28, 0.62)))
                n += 1
            print("slab joints", slot, n)

    def hedge(self):
        """Shrubs that look over the boundary walls from outside: their tops only, and only where there is ground for them to stand on (the river has none:
        there they hung over open water and in the lens)."""
        s, rng = self.s, self.rng
        n = 0
        land = Land()
        for w in s.walls(slots=["stone_wall"], min_len=8, min_h=2.5, min_area=20):
            if float(w["n"] @ (self.mid - s.on(w, (w["u0"] + w["u1"]) / 2, 0))) < 0:
                continue
            h = []
            for u in np.linspace(w["u0"] + 1, w["u1"] - 1, 7):
                p = s.on(w, u, w["y1"] - 0.2, 0.8)
                g, _ = s.ground(p[0], p[2], p[1])
                h.append(99 if g is None else w["y1"] - g)
            if np.median(h) > 12 or np.median(h) < 2.2:
                continue
            for u in np.arange(w["u0"] + 0.8, w["u1"] - 0.5, 0.9):
                if fbm(np.array([[u, w["o"]]]), 0.12, 21)[0] < 0.42:
                    continue
                u2 = u + rng.normal(0, 0.4)
                d = rng.uniform(1.2, 3.4)
                sc = rng.uniform(1.1, 1.9)
                base = w["y1"] - rng.uniform(0.75, 1.35) * sc
                q = s.on(w, u2, base, -d)
                g = float(land.h(q[0:1], q[2:3])[0])
                if g < land.y + 1.6 or base - g > 5.9:
                    continue
                self.put("shrub_02_%d" % rng.integers(4), s.on(w, u2, base, -d), float(rng.uniform(0, 6.28)), float(sc), sy=float(sc * rng.uniform(0.9, 1.2)))
                n += 1
        print("hedge", n)

    # ---- out
    def save(self):
        arr, meshes, groups = {}, [], []
        ranges = {"street_lamp_iron": (9, 24, 0), "hanging_industrial_lamp": (11, 24, 0), "crane_hook_scan": (10, 0, 0), "shrub_02": (16, 34, 110), "fern_02": (6, 14, 40), "grass_medium_02": (5, 11, 34),
                  "grass_tufts_dry": (8, 18, 45), "grass_dry_patches": (8, 20, 60), "weed_plant_02": (4, 9, 26), "dandelion_01": (4, 9, 26), "nettle_plant": (4, 9, 28)}
        for mesh, xs in sorted(self.items.items()):
            model = mesh.rsplit("_", 1)[0]
            z = self.models[model]
            cut = bool(z["cut"])
            lods = sorted(set(k.split("|")[1] for k in z.files if k.startswith(mesh + "|")))
            for l in lods:
                nm = "%s_l%s" % (mesh, l)
                surf = []
                for k in z.files:
                    q = k.split("|")
                    if q[0] == mesh and q[1] == l and q[3] == "V":
                        slot = q[2]
                        sn = slot.replace("p_", "")
                        b = "|".join(q[:3])
                        for a in ("V", "N", "UV", "T"):
                            arr["%s__%s__%s" % (nm, sn, a)] = z[b + "|" + a]
                        surf.append([sn, slot])
                meshes.append(dict(name=nm, surfaces=surf, tangent=not cut))
            cells = {}
            for x in xs:
                cells.setdefault((int(x[9] // CELL), int(x[11] // CELL)), []).append(x.tolist())
            r = ranges[model]
            for c, q in sorted(cells.items()):
                L = []
                for j, l in enumerate(lods):
                    a, b = (0 if j == 0 else r[j - 1]), r[j]
                    if j > 0 and a == 0:
                        break
                    L.append(["%s_l%s" % (mesh, l), a, b])
                sh = "none" if model in ("weed_plant_02", "dandelion_01", "nettle_plant") else ("%s_l%s" % (mesh, lods[min(1, len(lods) - 1)]) if model in ("street_lamp_iron", "hanging_industrial_lamp") else "%s_l%s" % (mesh, lods[-1]))
                groups.append(dict(name=model, xforms=q, lods=L, shadow=sh))
        g = os.path.join(WORK, "geo")
        np.savez(os.path.join(g, "props_models.npz"), **arr)
        json.dump(dict(meshes=meshes, groups=groups), open(os.path.join(g, "props_models.json"), "w"))
        print(len(meshes), "meshes", len(groups), "groups", sum(len(v) for v in self.items.values()), "instances")


if __name__ == "__main__":
    p = Props()
    p.lamps()
    p.feet()
    p.beds()
    p.joints()
    p.slab_joints()
    p.hedge()
    p.save()
