"""Mesh helpers for the hero builder: UV rasteriser, tangents, ray-cast AO, weights, GLB writer."""
import io, json, struct
import numpy as np
import numba as nb
import scipy.sparse as sp
from scipy import ndimage
from scipy.spatial import cKDTree


# ---------------------------------------------------------------- rasteriser
@nb.njit(cache=True)
def _raster(uv, at, size, img, mask):
    K = at.shape[2]
    for t in range(uv.shape[0]):
        x0, y0, x1, y1, x2, y2 = uv[t, 0, 0], uv[t, 0, 1], uv[t, 1, 0], uv[t, 1, 1], uv[t, 2, 0], uv[t, 2, 1]
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-12:
            continue
        a = max(0, int(np.floor(min(x0, x1, x2) - .5))); b = min(size - 1, int(np.ceil(max(x0, x1, x2) + .5)))
        c = max(0, int(np.floor(min(y0, y1, y2) - .5))); d = min(size - 1, int(np.ceil(max(y0, y1, y2) + .5)))
        for j in range(c, d + 1):
            py = j + .5
            for i in range(a, b + 1):
                px = i + .5
                l0 = ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) / den
                l1 = ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) / den
                l2 = 1 - l0 - l1
                if l0 < -1e-4 or l1 < -1e-4 or l2 < -1e-4:
                    continue
                mask[j, i] = 1
                for k in range(K):
                    img[j, i, k] = l0 * at[t, 0, k] + l1 * at[t, 1, k] + l2 * at[t, 2, k]


def raster(uv, tri, attr, size):
    """uv: per vertex 0..1 with v up. Returns (size, size, k) image with row 0 at the top, and mask."""
    p = np.c_[uv[:, 0] * size, (1 - uv[:, 1]) * size]
    attr = np.asarray(attr, np.float64)
    if attr.ndim == 1:
        attr = attr[:, None]
    img = np.zeros((size, size, attr.shape[1])); mask = np.zeros((size, size), np.uint8)
    _raster(p[tri].astype(np.float64), attr[tri], size, img, mask)
    return img, mask.astype(bool)


def dilate(img, mask, r=24):
    d, (iy, ix) = ndimage.distance_transform_edt(~mask, return_indices=True)
    out = img[iy, ix]
    far = d > r
    if far.any():
        m = img[mask].mean(0)
        out[far] = m
    return out


# ---------------------------------------------------------------- normals, tangents
def weld_by_pos(v, tol=1e-5):
    _, w = np.unique((v / tol).round().astype(np.int64), axis=0, return_inverse=True)
    return w.ravel()


def normals(v, tri, weld=None):
    """Angle-weighted smooth normals, shared across vertices with the same weld id."""
    e1 = v[tri[:, 1]] - v[tri[:, 0]]; e2 = v[tri[:, 2]] - v[tri[:, 0]]
    fn = np.cross(e1, e2); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-14)
    n = np.zeros_like(v) if weld is None else np.zeros((weld.max() + 1, 3))
    for k in range(3):
        a = v[tri[:, (k + 1) % 3]] - v[tri[:, k]]; b = v[tri[:, (k + 2) % 3]] - v[tri[:, k]]
        c = (a * b).sum(1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-14)
        w = np.arccos(np.clip(c, -1, 1))
        np.add.at(n, tri[:, k] if weld is None else weld[tri[:, k]], fn * w[:, None])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    return n if weld is None else n[weld]


def tangents(v, n, uv, tri):
    """MikkTSpace-like per-vertex tangents (vertices are already split at UV seams). uv has v up. Returns (nv, 4), w as in glTF."""
    e1 = v[tri[:, 1]] - v[tri[:, 0]]; e2 = v[tri[:, 2]] - v[tri[:, 0]]
    d1 = uv[tri[:, 1]] - uv[tri[:, 0]]; d2 = uv[tri[:, 2]] - uv[tri[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    s = np.where(det < 0, -1.0, 1.0)
    T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * s[:, None]; B = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * s[:, None]
    at = np.zeros_like(v); ab = np.zeros_like(v)
    for k in range(3):
        i = tri[:, k]; nn = n[i]
        a = v[tri[:, (k + 1) % 3]] - v[i]; b = v[tri[:, (k + 2) % 3]] - v[i]
        a = a - nn * (a * nn).sum(1, keepdims=True); b = b - nn * (b * nn).sum(1, keepdims=True)
        c = (a * b).sum(1) / np.maximum(np.linalg.norm(a, axis=1) * np.linalg.norm(b, axis=1), 1e-14)
        w = np.arccos(np.clip(c, -1, 1))[:, None]
        t = T - nn * (T * nn).sum(1, keepdims=True); t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-14)
        u = B - nn * (B * nn).sum(1, keepdims=True); u /= np.maximum(np.linalg.norm(u, axis=1, keepdims=True), 1e-14)
        np.add.at(at, i, t * w); np.add.at(ab, i, u * w)
    at /= np.maximum(np.linalg.norm(at, axis=1, keepdims=True), 1e-12)
    bad = np.linalg.norm(at, axis=1) < .5
    if bad.any():
        x = np.cross(n[bad], [0.0, 0, 1]); x /= np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-9); at[bad] = x
    w = np.sign((np.cross(n, at) * ab).sum(1)); w[w == 0] = 1
    return np.c_[at, w]


# ---------------------------------------------------------------- ambient occlusion
@nb.njit(cache=True)
def _build(cen, idx, lo, hi, leaf):
    n = len(cen); node = np.empty((2 * n + 2, 4), np.int64); stack = [(0, n, 0)]; cnt = 1
    while stack:
        a, b, me = stack.pop()
        node[me, 0] = a; node[me, 1] = b; node[me, 2] = -1; node[me, 3] = -1
        if b - a <= leaf:
            continue
        best = 0; bw = -1.0
        for k in range(3):
            mn = 1e9; mx = -1e9
            for i in range(a, b):
                c = cen[idx[i], k]; mn = min(mn, c); mx = max(mx, c)
            if mx - mn > bw:
                bw = mx - mn; best = k
        seg = idx[a:b].copy(); o = np.argsort(cen[seg, best]); idx[a:b] = seg[o]
        m = (a + b) // 2
        node[me, 2] = cnt; node[me, 3] = cnt + 1
        stack.append((a, m, cnt)); stack.append((m, b, cnt + 1)); cnt += 2
    return node[:cnt]


@nb.njit(cache=True)
def _boxes(node, idx, tlo, thi):
    n = len(node); blo = np.full((n, 3), 1e9); bhi = np.full((n, 3), -1e9)
    for i in range(n - 1, -1, -1):
        if node[i, 2] < 0:
            for q in range(node[i, 0], node[i, 1]):
                t = idx[q]
                for k in range(3):
                    blo[i, k] = min(blo[i, k], tlo[t, k]); bhi[i, k] = max(bhi[i, k], thi[t, k])
        else:
            for c in (node[i, 2], node[i, 3]):
                for k in range(3):
                    blo[i, k] = min(blo[i, k], blo[c, k]); bhi[i, k] = max(bhi[i, k], bhi[c, k])
    return blo, bhi


@nb.njit(cache=True, parallel=False)
def _ao(P, N, dirs, tv0, te1, te2, node, idx, blo, bhi, maxd, eps):
    out = np.empty(len(P)); st = np.empty(128, np.int64)
    for i in range(len(P)):
        nx, ny, nz = N[i]
        if abs(nz) < .9:
            ax, ay, az = -ny, nx, 0.0
        else:
            ax, ay, az = 0.0, -nz, ny
        l = np.sqrt(ax * ax + ay * ay + az * az); ax /= l; ay /= l; az /= l
        bx = ny * az - nz * ay; by = nz * ax - nx * az; bz = nx * ay - ny * ax
        hit = 0.0
        for r in range(len(dirs)):
            dx = dirs[r, 0] * ax + dirs[r, 1] * bx + dirs[r, 2] * nx
            dy = dirs[r, 0] * ay + dirs[r, 1] * by + dirs[r, 2] * ny
            dz = dirs[r, 0] * az + dirs[r, 1] * bz + dirs[r, 2] * nz
            ox = P[i, 0] + nx * eps; oy = P[i, 1] + ny * eps; oz = P[i, 2] + nz * eps
            ix = 1 / dx if abs(dx) > 1e-12 else 1e12; iy = 1 / dy if abs(dy) > 1e-12 else 1e12; iz = 1 / dz if abs(dz) > 1e-12 else 1e12
            top = 0; st[0] = 0; best = maxd
            while top >= 0:
                q = st[top]; top -= 1
                t0 = (blo[q, 0] - ox) * ix; t1 = (bhi[q, 0] - ox) * ix
                a = min(t0, t1); b = max(t0, t1)
                t0 = (blo[q, 1] - oy) * iy; t1 = (bhi[q, 1] - oy) * iy
                a = max(a, min(t0, t1)); b = min(b, max(t0, t1))
                t0 = (blo[q, 2] - oz) * iz; t1 = (bhi[q, 2] - oz) * iz
                a = max(a, min(t0, t1)); b = min(b, max(t0, t1))
                if b < max(a, 0.0) or a > best:
                    continue
                if node[q, 2] >= 0:
                    st[top + 1] = node[q, 2]; st[top + 2] = node[q, 3]; top += 2
                    continue
                for s in range(node[q, 0], node[q, 1]):
                    t = idx[s]
                    px = dy * te2[t, 2] - dz * te2[t, 1]; py = dz * te2[t, 0] - dx * te2[t, 2]; pz = dx * te2[t, 1] - dy * te2[t, 0]
                    det = te1[t, 0] * px + te1[t, 1] * py + te1[t, 2] * pz
                    if abs(det) < 1e-16:
                        continue
                    inv = 1 / det
                    sx = ox - tv0[t, 0]; sy = oy - tv0[t, 1]; sz = oz - tv0[t, 2]
                    u = (sx * px + sy * py + sz * pz) * inv
                    if u < 0 or u > 1:
                        continue
                    qx = sy * te1[t, 2] - sz * te1[t, 1]; qy = sz * te1[t, 0] - sx * te1[t, 2]; qz = sx * te1[t, 1] - sy * te1[t, 0]
                    v = (dx * qx + dy * qy + dz * qz) * inv
                    if v < 0 or u + v > 1:
                        continue
                    d = (te2[t, 0] * qx + te2[t, 1] * qy + te2[t, 2] * qz) * inv
                    if d > 0 and d < best:
                        best = d
            if best < maxd:
                hit += 1 - best / maxd
        out[i] = 1 - hit / len(dirs)
    return out


def ao(P, N, occ, rays=64, maxd=.14, eps=.0035, seed=0):
    """occ: list of (v, tri). Cosine-weighted AO in [0, 1], 1 = open, occlusion falls off to maxd."""
    v = []; t = []; k = 0
    for a, b in occ:
        v.append(a); t.append(b + k); k += len(a)
    v = np.concatenate(v); t = np.concatenate(t)
    a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    lo = np.minimum(np.minimum(a, b), c); hi = np.maximum(np.maximum(a, b), c)
    idx = np.arange(len(t)); node = _build((lo + hi) / 2, idx, lo, hi, 6); blo, bhi = _boxes(node, idx, lo, hi)
    i = np.arange(rays) + .5
    r = np.sqrt(i / rays); th = np.pi * (1 + 5 ** .5) * i
    dirs = np.c_[r * np.cos(th), r * np.sin(th), np.sqrt(1 - i / rays)]
    return _ao(P, N, dirs, a, b - a, c - a, node, idx, blo, bhi, maxd, eps)


# ---------------------------------------------------------------- weights
def adjacency(tri, n):
    e = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)).tocsr()
    A = ((A + A.T) > 0).astype(float); A.setdiag(0); A.eliminate_zeros()
    return A


def smooth_rows(A, X, it, k=.5, fix=None):
    D = np.maximum(np.asarray(A.sum(1)).ravel(), 1)[:, None]
    X0 = X
    for _ in range(it):
        Y = (1 - k) * X + k * (A @ X) / D
        X = Y if fix is None else np.where(fix[:, None], X0, Y)
    return X


def limit4(W):
    W = np.maximum(W, 0)
    o = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, o, 1)
    w[w < .004] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    o[w == 0] = 0
    return o, w


# ---------------------------------------------------------------- GLB
class GLB:
    def __init__(self):
        self.j = {"asset": {"version": "2.0", "generator": "tools/char/hero (skate-game)"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "skins": [], "materials": [], "textures": [],
                  "images": [], "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}], "accessors": [], "bufferViews": [], "animations": []}
        self.b = bytearray()

    def view(self, data, target=None):
        while len(self.b) % 4:
            self.b.append(0)
        v = {"buffer": 0, "byteOffset": len(self.b), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.b += data; self.j["bufferViews"].append(v)
        return len(self.j["bufferViews"]) - 1

    def acc(self, a, ctype, typ, target=None, minmax=False):
        dt = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1"}[ctype]
        a = np.asarray(a, dt)
        d = {"bufferView": self.view(a.tobytes(), target), "componentType": ctype, "count": len(a), "type": typ}
        if minmax:
            q = a.reshape(len(a), -1); d["min"] = [float(x) for x in q.min(0)]; d["max"] = [float(x) for x in q.max(0)]
        self.j["accessors"].append(d)
        return len(self.j["accessors"]) - 1

    def image(self, name, data, mime):
        self.j["images"].append({"name": name, "mimeType": mime, "bufferView": self.view(data)})
        self.j["textures"].append({"sampler": 0, "source": len(self.j["images"]) - 1, "name": name})
        return len(self.j["textures"]) - 1

    def save(self, path):
        if not self.j["animations"]:
            del self.j["animations"]
        while len(self.b) % 4:
            self.b.append(0)
        self.j["buffers"] = [{"byteLength": len(self.b)}]
        s = json.dumps(self.j, separators=(",", ":")).encode()
        s += b" " * (-len(s) % 4)
        with open(path, "wb") as f:
            f.write(b"glTF" + struct.pack("<II", 2, 12 + 8 + len(s) + 8 + len(self.b)))
            f.write(struct.pack("<I", len(s)) + b"JSON" + s)
            f.write(struct.pack("<I", len(self.b)) + b"BIN\0" + bytes(self.b))


def png(a):
    from PIL import Image
    b = io.BytesIO(); Image.fromarray(a).save(b, "PNG", compress_level=6); return b.getvalue()


def jpg(a, q=93):
    from PIL import Image
    b = io.BytesIO(); Image.fromarray(a).save(b, "JPEG", quality=q, subsampling=0); return b.getvalue()


def quat(R):
    """Rotation matrix to x, y, z, w."""
    t = np.trace(R)
    if t > 0:
        s = np.sqrt(t + 1) * 2; return np.array([(R[2, 1] - R[1, 2]) / s, (R[0, 2] - R[2, 0]) / s, (R[1, 0] - R[0, 1]) / s, s / 4])
    i = int(np.argmax(np.diag(R))); j, k = (i + 1) % 3, (i + 2) % 3
    s = np.sqrt(max(1 + R[i, i] - R[j, j] - R[k, k], 1e-12)) * 2
    q = np.zeros(4); q[i] = s / 4; q[j] = (R[j, i] + R[i, j]) / s; q[k] = (R[k, i] + R[i, k]) / s; q[3] = (R[k, j] - R[j, k]) / s
    return q
