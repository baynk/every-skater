#!/usr/bin/env python3
"""What shows through what, as game/tests/cloth_seen.gd counts it, without a graphics card: the cloth is worked out by cloth_cpu, he is drawn here in
flat numbers from the same eight sides with what the game's vertex shaders do (how much nearer or further off a thing is drawn), and counted the same way.

  godot --headless --fixed-fps 60 --path GAME -s res://tests/cloth_frames.gd -- --part moves --every 6 --out F.bin --bodies B.bin
  .venv/bin/python -I tools/char/cloth_cpu/kernels.py GAME --frames F.bin --out DIR
  .venv/bin/python -I tools/char/cloth_cpu/seen.py DIR F.bin B.bin [--json OUT.json] [--jobs 3] [--threads 3] [--only "NAME;NAME"] [--worst 8]
        [--show "NAME:frame,frame;NAME:frame" --out DIR [--sides 0,2,5] [--size 420] [--dist 2.2] [--look 0.25] [--at Hips] [--marks]]

--show: clay pictures of those frames instead (a column for each side, a row for each frame), --marks: what is counted is painted on them.
Limits and kinds: at the head of cloth_seen.gd; how near the two come: tools/char/tests/test_seen_cpu.py."""
import json, os, struct, subprocess, sys
import numpy as np
import numba as nb

KINDS = ["jeans through shirt", "skin through shirt", "arm through shirt", "hole in shirt", "sock through leg", "shoe through leg", "hole in leg", "shirt through leg", "skin through jeans", "hand in cloth", "shoe in deck", "bare waist", "jeans over shirt", "skin over shirt", "hem in leg"]
SPOT, VIEWS_PC, MOST, SIDE, VIEWS, EDGE = 4, 0.5, 60, 400, 8, 0.004
FOV, NEAR_HIGH, NEAR_LOW, DIST = 26.0, 0.85, 0.35, 3.9


def header(path):
    b = open(path, "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); return h, 4 + n


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)


class Him:
    """Every mesh of him and of his board, and where they are in a frame."""

    def __init__(self, path, cloth):
        self.h, at = header(path); raw = np.memmap(path, np.uint8, "r", at, (self.h["raw"],)); get = lambda e, k, t, n: np.frombuffer(raw[e[k][0]:e[k][0] + e[k][1]].tobytes(), t).reshape(-1, n)
        self.nf = int(self.h["floats"]); self.at = at + int(self.h["raw"]); self.path = path; self.cloth = cloth["mesh_at"]; self.m = []
        for e in self.h["meshes"]:
            q = dict(name=e["name"], v=get(e, "v", "<f4", 3).astype(float), n=get(e, "n", "<f4", 3).astype(float), f=get(e, "f", "<i4", 3).astype(np.int64), set=e["set"], under=e["under"], thing=e.get("thing", -1), skin=e["skin"])
            q["c"] = get(e, "c", "<f4", 4).astype(float) if "c" in e else np.ones((len(q["v"]), 4))
            if e["skin"]:
                q["b"] = get(e, "b", "<i4", e["per"]); q["w"] = get(e, "w", "<f4", e["per"]).astype(float); bi = np.array(e["binds"]); q["bone"] = bi[:, 0].astype(int); q["bind"] = bi[:, 1:].reshape(-1, 4, 3).transpose(0, 2, 1); q["names"] = e["names"]
            c = np.cross(q["v"][q["f"][:, 1]] - q["v"][q["f"][:, 0]], q["v"][q["f"][:, 2]] - q["v"][q["f"][:, 0]]); q["turn"] = 1.0 if (c * q["n"][q["f"][:, 0]]).sum() > 0 else -1.0
            nm = q["name"]; q["cut"] = q["v"][:, 1].copy(); nv = len(q["v"])
            q["out"], q["in"] = (1, 2) if nm == "TshirtMesh" else (3, 4) if nm == "TrousersMesh" else (11, 11) if nm == "ShoesMesh" else (10, 10) if q["under"] else (12, 12)
            q["up"] = 13 if nm == "TrousersMesh" else q["out"]; q["ids"] = self._arms(q) if nm == "ArmsMesh" else None; q["fold"] = self._fold(q) if nm == "TshirtMesh" else np.zeros(nv); self.m.append(q)

    @staticmethod
    def _arms(q):
        H = ["Hand", "Thumb", "Index", "Middle", "Ring", "Little"]; hand = np.array([any(p in n for p in H) for n in q["names"]]); limb = np.array([any(p in n for p in ("Arm", "Forearm", "Shoulder")) for n in q["names"]])
        h = (q["w"] * hand[q["b"]]).sum(1); l = (q["w"] * limb[q["b"]]).sum(1); x, y, z = q["v"].T
        sleeve = .625 * np.abs(x) - .781 * y + .028 * z < -.703
        return np.where(y < .5, 9, np.where((y < 1.2) & (np.abs(x) < .25) & (h + l < .3), 8, np.where(h > .5, 6, np.where((np.abs(x) < .16) | (l < .5), 7, np.where(sleeve, 14, 5))))).astype(np.int64)

    @staticmethod
    def _fold(q):
        v, n = q["v"], q["n"]; fv = np.c_[np.abs(v[:, 0]), v[:, 1:]]; fn = np.c_[np.where(v[:, 0] < 0, -n[:, 0], n[:, 0]), n[:, 1:]]; a = np.array([.512, -.858, -.043]); fr = fv - np.array([.287, 1.268, .073]); fr -= a * (fr @ a)[:, None]
        hem = (v[:, 1] < .86) & (fn[:, 0] * fv[:, 0] + fn[:, 2] * (fv[:, 2] - .03) < 0); sl = (fv @ np.array([.625, -.781, .028]) > -.725) & (v[:, 1] > 1.0) & ((fn * fr).sum(1) < 0)
        return (hem | sl).astype(float)

    def frame(self, i):
        return np.fromfile(self.path, "<f4", self.nf, offset=self.at + i * self.nf * 4).astype(float)

    def place(self, body, cl):
        """World places and normals of every vertex: [(x, n, more)] for each mesh. cl: what cloth_cpu streams for this frame."""
        T = body.reshape(-1, 4, 3).transpose(0, 2, 1); S = T[0]; nb_ = len(self.h["bones"]); out = []
        for q in self.m:
            if q["name"] in self.cloth:
                a, k = [int(z) for z in self.cloth[q["name"]]]; c = cl[a:a + k]; x = c[:, :3].astype(float); e = c[:, 4:6].astype(float); n = np.c_[e, 1 - np.abs(e).sum(1)]; t = np.maximum(-n[:, 2], 0); n[:, 0] += np.where(n[:, 0] >= 0, -t, t); n[:, 1] += np.where(n[:, 1] >= 0, -t, t); more = np.abs(c[:, 3].astype(float)) - 1
            elif q["skin"]:
                B = T[1 + q["bone"]]; M = np.einsum("bij,bjk->bik", B[:, :, :3], q["bind"][:, :, :3]); o = np.einsum("bij,bj->bi", B[:, :, :3], q["bind"][:, :, 3]) + B[:, :, 3]
                W = np.einsum("vk,vkij->vij", q["w"], M[q["b"]]); x = np.einsum("vij,vj->vi", W, q["v"]) + np.einsum("vk,vkj->vj", q["w"], o[q["b"]]); n = np.einsum("vij,vj->vi", W, q["n"]); more = np.zeros(len(x))
            else:
                P = T[1 + nb_ + q["thing"]]; out.append((q["v"] @ P[:, :3].T + P[:, 3], unit(q["n"] @ P[:, :3].T), np.zeros(len(q["v"])))); continue
            out.append((x @ S[:, :3].T + S[:, 3], unit(n @ S[:, :3].T), more))
        return S, T[1:1 + nb_], out


def camera(S, p, fw, side, dist, high, fov):
    d = np.array([fw[0] * np.cos(side) + fw[2] * np.sin(side), 0, -fw[0] * np.sin(side) + fw[2] * np.cos(side)]); eye = p + d * dist + np.array([0, high, 0])
    z = unit(eye - p); x = unit(np.cross([0, 1.0, 0], z)); y = np.cross(z, x); return eye, np.array([x, y, z]), 1 / np.tan(np.radians(fov) / 2)


def moved(q, v, n, more):
    """Where the vertex shader has a vertex for the depth test (v, n: in the camera's axes)."""
    s = q["set"]; u = unit(v)
    if "lift" in s:
        up = s["lift"] + s.get("lift_low", 0) * smooth(.34, .18, q["cut"]) + np.maximum(more, 0); far = np.minimum(more, 0); f = -(n * u).sum(1)
        return v - u * (far - s.get("inside", 0) * smooth(.10, .45, -f) + up * smooth(.02, .35, f))[:, None]
    if s.get("sink", 0) > 0:
        near = s.get("fore", 0) * q["c"][:, 2] * smooth(.02, .35, -(n * u).sum(1)) if s.get("fore", 0) else 0.0
        return v + u * (s["sink"] * q["c"][:, 0] - near)[:, None]
    if s.get("lining", 0) > 0:
        return v + u * (s["lining"] * (1 - q["c"][:, 3]))[:, None]
    return v


@nb.njit(cache=True, fastmath=False)
def raster(mode, N, sx, sy, iz, qz, f, turn, a0, a1, a2, flat, depth, img, dist, aux, nor):
    """mode 0: flat numbers (a0: rest height, flat: number of a vertex or (out, in, up)); 1: the wall (front faces; a0 rest height, a1 in a fold);
    2: faces before the wall (qz: their depth pulled back, a1: pushed forward), counted into aux; 3: clay (a0..a2: normal, into nor), img gets the mesh's number."""
    for t in range(len(f)):
        i0, i1, i2 = f[t, 0], f[t, 1], f[t, 2]
        x0, y0, x1, y1, x2, y2 = sx[i0], sy[i0], sx[i1], sy[i1], sx[i2], sy[i2]
        area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if area == 0.0:
            continue
        front = area * turn < 0.0
        if mode == 1 and not front:
            continue
        p = i0
        if area < 0.0:
            i1, i2 = i2, i1; x1, y1, x2, y2 = x2, y2, x1, y1; area = -area
        xa = max(int(np.floor(min(x0, x1, x2) - .5)), 0); xb = min(int(np.ceil(max(x0, x1, x2) - .5)), N - 1); ya = max(int(np.floor(min(y0, y1, y2) - .5)), 0); yb = min(int(np.ceil(max(y0, y1, y2) - .5)), N - 1)
        if xb < xa or yb < ya:
            continue
        l01 = (y1 == y0 and x1 > x0) or y1 < y0; l12 = (y2 == y1 and x2 > x1) or y2 < y1; l20 = (y0 == y2 and x0 > x2) or y0 < y2
        for y in range(ya, yb + 1):
            py = y + .5
            for x in range(xa, xb + 1):
                px = x + .5
                e2 = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
                if e2 < 0.0 or (e2 == 0.0 and not l01):
                    continue
                e0 = (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)
                if e0 < 0.0 or (e0 == 0.0 and not l12):
                    continue
                e1 = (x0 - x2) * (py - y2) - (y0 - y2) * (px - x2)
                if e1 < 0.0 or (e1 == 0.0 and not l20):
                    continue
                w0, w1, w2 = e0 / area, e1 / area, e2 / area
                if mode == 2:
                    q = (w0 * qz[i0] + w1 * qz[i1] + w2 * qz[i2]) if front else (w0 * a1[i0] + w1 * a1[i1] + w2 * a1[i2])
                    if q >= depth[y, x]:
                        aux[y, x] += 1 if front else -1
                    continue
                q = w0 * qz[i0] + w1 * qz[i1] + w2 * qz[i2]
                if q <= depth[y, x]:
                    continue
                z = w0 * iz[i0] + w1 * iz[i1] + w2 * iz[i2]
                if mode == 0:
                    depth[y, x] = q
                    dist[y, x] = 1.0 / z
                    if len(flat) > 3:
                        img[y, x] = flat[p]
                    else:
                        cut = (w0 * a0[i0] * iz[i0] + w1 * a0[i1] * iz[i1] + w2 * a0[i2] * iz[i2]) / z
                        img[y, x] = (flat[2] if cut > 0.845 else flat[0]) if front else flat[1]
                elif mode == 1:
                    if (w0 * a1[i0] * iz[i0] + w1 * a1[i1] * iz[i1] + w2 * a1[i2] * iz[i2]) / z > 0.5:
                        continue
                    depth[y, x] = q
                    dist[y, x] = 1.0 / z
                    img[y, x] = 2 if (w0 * a0[i0] * iz[i0] + w1 * a0[i1] * iz[i1] + w2 * a0[i2] * iz[i2]) / z < 0.86 else 1
                else:
                    depth[y, x] = q
                    img[y, x] = flat[0] if front else flat[1]
                    s = 1.0 if front else -1.0
                    nor[y, x, 0] = s * (w0 * a0[i0] * iz[i0] + w1 * a0[i1] * iz[i1] + w2 * a0[i2] * iz[i2]) / z
                    nor[y, x, 1] = s * (w0 * a1[i0] * iz[i0] + w1 * a1[i1] * iz[i1] + w2 * a1[i2] * iz[i2]) / z
                    nor[y, x, 2] = s * (w0 * a2[i0] * iz[i0] + w1 * a2[i1] * iz[i1] + w2 * a2[i2] * iz[i2]) / z
                    dist[y, x] = 1.0 / z


_DX = np.array([1, 1, 0, -1, -1, -1, 0, 1]); _DY = np.array([0, 1, 1, 1, 0, -1, -1, -1])


@nb.njit(cache=True)
def shut(img, dist, x, y, own, by, r, N, DX, DY):
    for d in range(8):
        n = int(r / 1.414) if d & 1 else r
        ok = False; z = dist[y, x]
        for s in range(1, n + 1):
            qx, qy = x + DX[d] * s, y + DY[d] * s
            inside = 0 <= qx < N and 0 <= qy < N
            b = 1 << (img[qy, qx] if inside else 0); fz = dist[qy, qx] if inside else 0.0
            if b & own:
                z = fz; continue
            ok = (b & by) != 0 and z - fz < 0.025
            break
        if not ok:
            return False
    return True


@nb.njit(cache=True)
def count(img, dist, wall, wdist, nt, na, R, M, N, DX, DY):
    """COUNT of cloth_seen.gd"""
    OU, SH, TR, AR, HA, WA, SO, HO, BO = 1 << 1, 1 << 1 | 1 << 2, 1 << 3 | 1 << 4 | 1 << 13, 1 << 5 | 1 << 14, 1 << 6, 1 << 8, 1 << 9, 1 << 11, 1 << 12
    for y in range(N):
        for x in range(N):
            i = img[y, x]
            if i == 0:
                continue
            m = 0; hem = wall[y, x] == 2; gap = wdist[y, x] - dist[y, x]; over = wall[y, x] > 0 and gap > 0.0
            if i == 3 or i == 4 or i == 13:
                if shut(img, dist, x, y, TR, OU, 26, N, DX, DY): m |= 1 << 0
                if i == 4 and shut(img, dist, x, y, 1 << 4, 1 << 3 | 1 << 13, 26, N, DX, DY): m |= 1 << 6
                if i != 4 and over and nt[y, x] > 0 and gap < 0.080:
                    if i == 13: m |= 1 << 12
                    if hem: m |= 1 << 14
            elif i == 8:
                m |= 1 << 11
                if shut(img, dist, x, y, WA, SH, 26, N, DX, DY): m |= 1 << 1
                if shut(img, dist, x, y, WA, TR, 26, N, DX, DY): m |= 1 << 8
            elif i == 5 or i == 14:
                if shut(img, dist, x, y, AR | HA, SH, 18, N, DX, DY): m |= 1 << 2
            elif i == 1 or i == 2:
                if i == 2 and shut(img, dist, x, y, 1 << 2, 1 << 1, 26, N, DX, DY): m |= 1 << 3
                if shut(img, dist, x, y, SH, TR, 26, N, DX, DY): m |= 1 << 7
            elif i == 9:
                if shut(img, dist, x, y, SO, TR, 26, N, DX, DY): m |= 1 << 4
            elif i == 11:
                if shut(img, dist, x, y, HO, TR, 26, N, DX, DY): m |= 1 << 5
                if shut(img, dist, x, y, HO, BO, 12, N, DX, DY): m |= 1 << 10
            elif i == 6:
                if shut(img, dist, x, y, HA | AR, SH | TR, 10, N, DX, DY): m |= 1 << 9
            if (i == 14 or i == 7 or i == 8) and over and na[y, x] > 0 and gap < 0.050: m |= 1 << 13
            for k in range(15):
                if m >> k & 1: R[k] += 1
            M[y, x] = m


def seen_from(him, placed, eye, A, foc, N, R, want_marks=False):
    """One view: the picture in flat numbers, and what is counted in it."""
    depth, img, dist = np.zeros((N, N)), np.zeros((N, N), np.int64), np.full((N, N), 2.0); wd, wall, wdist = np.zeros((N, N)), np.zeros((N, N), np.int64), np.zeros((N, N)); nt, na = np.zeros((N, N), np.int64), np.zeros((N, N), np.int64); no, n3 = np.zeros(1), np.zeros((1, 1, 3)); again = []
    for q, (x, n, more) in zip(him.m, placed):
        v = (x - eye) @ A.T
        if (v[:, 2] > -.1).any():
            continue                                                      # (a thing far away: not there)
        iz = -1 / v[:, 2]; sx = (foc * v[:, 0] * iz + 1) * .5 * N; sy = (1 - foc * v[:, 1] * iz) * .5 * N; mv = moved(q, v, n @ A.T, more); flat = q["ids"] if q["ids"] is not None else np.array([q["out"], q["in"], q["up"]])
        raster(0, N, sx, sy, iz, -1 / mv[:, 2], q["f"], q["turn"], q["cut"], no, no, flat, depth, img, dist, nt, n3)
        if q["name"] == "TshirtMesh":
            raster(1, N, sx, sy, iz, iz, q["f"], q["turn"], q["cut"], q["fold"], no, flat, wd, wall, wdist, nt, n3)
        elif q["name"] in ("TrousersMesh", "ArmsMesh"):
            again.append((q, v, sx, sy, iz))
    for q, v, sx, sy, iz in again:
        u = unit(v); raster(2, N, sx, sy, iz, -1 / (v + u * EDGE)[:, 2], q["f"], q["turn"], no, -1 / (v - u * EDGE)[:, 2], no, np.zeros(1, np.int64), wd, img, dist, nt if q["name"] == "TrousersMesh" else na, n3)
    M = np.zeros((N, N), np.int64); count(img, dist, wall, wdist, nt, na, R, M, N, _DX, _DY)
    return (img, dist, M) if want_marks else None


def facing(S):
    fw = S[:, 2].copy(); fw[1] = 0; return unit(fw) if np.linalg.norm(fw) > .2 else np.array([0, 0, 1.0])


def look(him, body, cl):
    S, B, placed = him.place(body, cl); hips = S[:, :3] @ B[him.h["bones"].index("Hips")][:, 3] + S[:, 3]; fw = facing(S); R = np.zeros((VIEWS, 16), np.int64)
    for i in range(VIEWS):
        eye, A, foc = camera(S, hips, fw, 2 * np.pi * i / VIEWS + .35, DIST, NEAR_HIGH if i % 2 == 0 else NEAR_LOW, FOV); seen_from(him, placed, eye, A, foc, SIDE, R[i])
    return R


COL = {1: (.86, .83, .74), 2: (.55, .50, .46), 3: (.28, .40, .60), 4: (.20, .24, .34), 5: (.60, .40, .28), 6: (.66, .45, .32), 7: (.60, .40, .28), 8: (.62, .42, .30), 9: (.92, .92, .90), 10: (.45, .36, .30), 11: (.20, .20, .22), 12: (.35, .33, .30), 13: (.28, .40, .60), 14: (.60, .40, .28)}
MARK = {0: (1, 1, 0), 12: (1, 1, 0), 1: (0, 1, 1), 13: (0, 1, 1), 2: (1, .5, 0), 14: (.4, .4, 1), 7: (1, 0, 0), 3: (.1, .1, .1), 5: (1, 0, 1), 8: (1, .2, .6)}


def clay(him, placed, eye, A, foc, N, marks):
    """He as he is drawn, of clay: two lights, no shadows but a little of what is turned down."""
    depth, img, dist, nor = np.zeros((N, N)), np.zeros((N, N), np.int64), np.full((N, N), 2.0), np.zeros((N, N, 3)); no, n2 = np.zeros(1), np.zeros((1, 1), np.int64)
    for q, (x, n, more) in zip(him.m, placed):
        v = (x - eye) @ A.T
        if (v[:, 2] > -.1).any():
            continue
        iz = -1 / v[:, 2]; sx = (foc * v[:, 0] * iz + 1) * .5 * N; sy = (1 - foc * v[:, 1] * iz) * .5 * N; mv = moved(q, v, n @ A.T, more)
        flat = np.array([q["out"] if q["ids"] is None else 5, q["in"] if q["ids"] is None else 5, 0]); parts = [(q["f"], flat)]
        if q["ids"] is not None:
            parts = [(q["f"][q["ids"][q["f"][:, 0]] == k], np.array([k, k, k])) for k in np.unique(q["ids"])]
        for f, fl in parts:
            if len(f):
                raster(3, N, sx, sy, iz, -1 / mv[:, 2], f, q["turn"], n[:, 0], n[:, 1], n[:, 2], fl, depth, img, dist, n2, nor)
    n = unit(nor); sun = unit(np.array([-.45, .75, .35]) @ np.eye(3)); col = np.zeros((N, N, 3))
    for k, c in COL.items():
        col[img == k] = c
    lit = np.clip(n @ sun, 0, 1) * .85 + (.5 + .5 * n[..., 1]) * .42 + .06; pic = np.where((img > 0)[..., None], np.clip(col * lit[..., None], 0, 1) ** (1 / 1.8), np.array([.56, .60, .65]))
    if marks:
        R = np.zeros(16, np.int64); im, _, M = seen_from(him, placed, eye, A, foc, N, R, True)
        for k, c in MARK.items():
            pic[(M >> k) & 1 == 1] = c
    return (pic * 255).astype(np.uint8)


_him = None


def _init(path, cloth):
    global _him
    _him = Him(path, cloth)
    try:
        os.nice(1)
    except OSError:
        pass


def _work(a):
    i, cl = a
    return i, look(_him, _him.frame(i), np.frombuffer(cl, "<f4").reshape(-1, 6))


def stream(cpu, frames, nr, threads, only=None):
    p = subprocess.Popen([os.path.join(cpu, "cloth_cpu"), os.path.join(cpu, "cloth.bin"), frames, "/dev/stdout", "--what", "seen", "--threads", str(threads)] + (["--only", only] if only else []), stdout=subprocess.PIPE)
    size = nr * 24
    while True:
        b = p.stdout.read(size)
        if len(b) < size:
            break
        yield b
    p.wait()


def tell(rows, js, worst):
    rep = {"frames": len(rows), "kinds": {}, "by": "seen.py"}; fails = 0; views = len(rows) * VIEWS; print("%d frames, %d views" % (len(rows), views))
    for k, nm in enumerate(KINDS):
        A = np.array([r[2][:, k] for r in rows]).reshape(len(rows), VIEWS); top = A.max(1); pc = 100.0 * (A >= SPOT).sum() / max(views, 1); fpc = 100.0 * (A >= SPOT).any(1).mean(); o = [i for i in np.argsort(-top, kind="stable") if top[i] > 0]; lst = [[int(top[i]), rows[i][0], int(rows[i][1]), int(A[i].argmax())] for i in o]
        ok = nm == "bare waist" or (pc <= VIEWS_PC and top.max() <= MOST); fails += not ok; rep["kinds"][nm] = dict(views_pc=pc, frames_pc=fpc, mean_px=float(A.mean()), most_px=int(top.max()), ok=bool(ok), worst=lst[:60])
        print("%-5s%-20s in %5.2f %% of views, %5.1f %% of frames; mean %6.3f px, most %4d | %s" % ("ok" if ok else "FAIL", nm, pc, fpc, A.mean(), top.max(), ", ".join("%s:%d/%d %d" % (a, b, c, n) for n, a, b, c in lst[:worst])))
    if js:
        json.dump(rep, open(js, "w"), indent=1)
    print("%d failures" % fails); return fails


def main():
    a = sys.argv[1:]; opt = lambda k, d: a[a.index(k) + 1] if k in a else d
    cpu, frames, bodies = a[:3]; cloth, _ = header(os.path.join(cpu, "cloth.bin")); nr = int(cloth["render"]); bh, _ = header(bodies); only = opt("--only", None); threads = int(opt("--threads", "3"))
    index = [(nm, f) for nm, fs in bh["plays"] for f in fs]; keep = [i for i, (nm, f) in enumerate(index) if only is None or ";" + nm + ";" in ";" + only + ";"]
    if "--show" in a:
        from PIL import Image, ImageDraw
        want = {}; N = int(opt("--size", "420")); sides = [float(s) for s in opt("--sides", "0,2,4,6").split(",")]; out = opt("--out", "."); os.makedirs(out, exist_ok=True); him = Him(bodies, cloth); dist, up, at, fov = float(opt("--dist", "2.4")), float(opt("--look", "0.1")), opt("--at", "Hips"), float(opt("--fov", "34"))
        for e in opt("--show", "").split(";"):
            if e:
                nm, fs = e.rsplit(":", 1); want[nm] = [int(z) for z in fs.split(",")]
        only = ";".join(want); keep = [i for i, (nm, f) in enumerate(index) if nm in want]; got = {}
        for i, cl in zip(keep, stream(cpu, frames, nr, threads, only)):
            nm, f = index[i]
            if f not in want[nm]:
                continue
            S, B, placed = him.place(him.frame(i), np.frombuffer(cl, "<f4").reshape(-1, 6)); p = S[:, :3] @ B[him.h["bones"].index(at)][:, 3] + S[:, 3] + np.array([0, up, 0]); row = []
            for s in sides:
                eye, A, foc = camera(S, p, facing(S), 2 * np.pi * s / VIEWS + .35, dist, float(opt("--high", "0.3")), fov); row.append(clay(him, placed, eye, A, foc, N, "--marks" in a))
            got.setdefault(nm, []).append((f, np.concatenate(row, 1)))
        for nm, rows in got.items():
            im = Image.fromarray(np.concatenate([r for _, r in sorted(rows, key=lambda z: z[0])], 0)); d = ImageDraw.Draw(im)
            for k, (f, _) in enumerate(sorted(rows, key=lambda z: z[0])):
                d.text((4, 4 + k * N), "%s:%d" % (nm, f), fill=(255, 255, 255))
            im.save(os.path.join(out, nm.replace(" ", "_").replace("(", "").replace(")", "") + ".jpg"), quality=90); print("made", nm)
        return 0
    import multiprocessing as mp
    rows = [None] * len(index); jobs = int(opt("--jobs", "3"))
    _init(bodies, cloth); first = True
    with mp.get_context("fork").Pool(jobs, _init, (bodies, cloth)) as pool:
        for i, R in pool.imap_unordered(_work, zip(keep, stream(cpu, frames, nr, threads, only)), chunksize=1):
            rows[i] = [index[i][0], index[i][1], R]
    return 1 if tell([r for r in rows if r is not None], opt("--json", None), int(opt("--worst", "8"))) else 0


if __name__ == "__main__":
    sys.exit(main())
