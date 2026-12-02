"""Other people: who looks on at the place. Eight of the Rocketbox avatars (MIT) with what Rocketbox clips do (MIT), each once, standing, sitting, talking where nobody can ride to.

.venv/bin/python tools/art/people.py [raw folder]      (after bl_people.py) writes $ART_WORK/out/people.json, people.bin and people_*.png; tools/art/gd/build.gd people makes game/art/props/people.res of them.

Each is one mesh, its bones' matrices for every fifteenth of a second are rows of one picture, which the vertex shader reads (game/art/shaders/people.gdshader): no skeleton in the game, nothing to do for the processor but to count."""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.environ.get("ASSETS_SRC", os.path.join(os.path.dirname(os.path.realpath(os.path.join(ROOT, "work"))), "assets_src"))
WORK = os.environ.get("ART_WORK", os.path.join(ROOT, "work", "art"))
FPS = 15.0
SEAM = 14                                   # so many pictures at the end of a clip go over into its beginning

# a clip: from which second, how many seconds of it
CLIPS = {
    "m_idle_neutral_03": (0.5, 14.0),
    "m_idle_waiting_01": (2.0, 16.0),
    "m_idle_look_around_03": (0.0, 11.5),
    "m_cell_phone_textmessage": (6.0, 14.0),
    "m_gestic_talk_cool": (0.0, 14.0),
    "m_gestic_listen_neutral_01": (0.0, 12.0),
    "m_crouch_idle": (0.0, 6.5),
    "m_sit_chair_idle_relaxed_01": (2.0, 16.0),
    "m_sit_table_idle_look_around": (0.0, 8.5),
    "m_take_picture": (0.0, 12.0),
    "m_sit_table_idle_relaxed_01": (3.0, 14.0),
    "m_headphones_idle": (2.0, 14.0),
    "m_drink_idle": (1.0, 14.0),
    "m_claphands_01": (0.0, 5.0),
    "m_cheer_01": (4.0, 5.0),
    "m_cheer_03": (2.0, 5.0),
    "m_walk_cool_01": (0.0, 20.0),
}

# Who they are. body, head: how their colours are toned (saturation, brightness); plain: patches of the body's picture that lose what is printed there (x0, y0, x1, y1 of 1, how much);
# does: what they do the time they are not needed, glad: what they do when something was worth it (or none); seat: they sit that high (None: they stand)
# at: where (x, what they stand or sit on, z; sitters: the edge they sit on is before their seat), yaw: which way they look (degrees, 0: +z, 90: +x), off: so far from where anybody can ride (metres, work/world2/spots.py)
CAST = [
    {"id": "plaid", "who": "Delivery_Male_01", "body": (0.80, 0.92), "head": (0.9, 0.95), "plain": [], "does": "m_sit_table_idle_look_around", "glad": None, "at": (24.75, 9.6, -55.26), "yaw": 6.0, "off": 2.6},
    {"id": "black", "who": "Female_Adult_12", "body": (0.25, 1.0), "head": (0.95, 1.0), "plain": [(0.52, 0.55, 0.60, 0.64)], "does": "m_sit_chair_idle_relaxed_01", "glad": None, "at": (25.85, 9.6, -55.26), "yaw": -14.0, "off": 2.6},
    {"id": "hood", "who": "Male_Adult_18", "body": (0.95, 0.95), "head": (0.95, 1.0), "plain": [], "does": "m_crouch_idle", "glad": None, "at": (13.4, 9.6, -55.30), "yaw": 8.0, "off": 2.6},
    {"id": "tall", "who": "Male_Adult_20", "body": (0.55, 0.95), "head": (0.95, 0.95), "plain": [], "does": "m_sit_table_idle_relaxed_01", "glad": None, "at": (-51.76, 9.6, -31.0), "yaw": 84.0, "off": 4.6},
    {"id": "blue", "who": "Male_Adult_16", "body": (0.70, 0.85), "head": (0.9, 0.95), "plain": [(0.42, 0.52, 0.58, 0.75)], "does": "m_headphones_idle", "glad": "m_claphands_01", "at": (-6.4, 15.4, 18.35), "yaw": 172.0, "off": 7.8},
    {"id": "jacket", "who": "Male_Adult_17", "body": (0.62, 0.80), "head": (0.95, 0.95), "plain": [(0.51, 0.48, 0.58, 0.54)], "does": "m_cell_phone_textmessage", "glad": "m_cheer_01", "at": (-39.6, 15.4, 18.4), "yaw": 160.0, "off": 7.4},
    {"id": "brown", "who": "Male_Adult_20", "body": (1.0, 1.15), "head": (0.95, 0.95), "plain": [], "does": "m_gestic_talk_cool", "glad": "m_cheer_03", "at": (-33.2, 15.4, 18.5), "yaw": 118.0, "off": 8.2},
    {"id": "grey", "who": "Female_Adult_08", "body": (0.85, 0.95), "head": (0.95, 1.0), "plain": [(0.41, 0.47, 0.60, 0.63)], "does": "m_gestic_listen_neutral_01", "glad": "m_claphands_01", "at": (-32.1, 15.4, 18.35), "yaw": -128.0, "off": 8.2},
    # over the arches of the undercroft: takes a picture of who comes out
    {"id": "camera", "who": "Male_Adult_16", "body": (0.30, 0.85), "head": (0.9, 0.9), "plain": [(0.42, 0.52, 0.58, 0.75)], "does": "m_take_picture", "glad": "m_claphands_01", "at": (44.2, 15.4, 18.35), "yaw": 176.0, "off": 7.6, "far": 58.0},
]


def polar(R):
    """The rotation nearest to a 3 x 3 matrix (any number of them)."""
    u, _, v = np.linalg.svd(R)
    d = np.linalg.det(u @ v)
    u[..., :, 2] *= d[..., None]
    return u @ v


def fit(raw, clip, names_clip):
    """An avatar's bones through a clip: turned as the clip's are, as long as its own. G (n, bones, 4, 4) of the avatar; its feet on 0."""
    names = [str(n) for n in raw["names"]]
    parent = raw["parent"]
    rest = raw["rest"]
    Rr = polar(rest[:, :3, :3])
    pr = rest[:, :3, 3]
    at = {str(n): i for i, n in enumerate(names_clip)}
    Rc = polar(clip[:, :, :3, :3].astype(float))
    pc = clip[:, :, :3, 3].astype(float)
    n = len(clip)
    out = np.zeros((n, len(names), 4, 4))
    out[..., 3, 3] = 1
    hip = names.index("Bip01 Pelvis")
    tall = pr[hip, 1] / max(np.median(pc[:, at["Bip01 Pelvis"], 1]), 0.75 * pr[hip, 1])
    done = np.zeros(len(names), bool)
    for i, b in enumerate(names):
        p = parent[i]
        R = Rc[:, at[b]] if b in at else (out[:, p, :3, :3] @ (Rr[p].T @ Rr[i]) if p >= 0 else np.repeat(Rr[i][None], n, 0))
        if p < 0 or b == "Bip01 Pelvis":
            x = pc[:, at[b]] * tall if b in at else np.repeat(pr[i][None], n, 0)
        else:
            assert done[p], b
            x = out[:, p, :3, 3] + np.einsum("nij,j->ni", out[:, p, :3, :3], Rr[p].T @ (pr[i] - pr[p]))
        out[:, i, :3, :3] = R
        out[:, i, :3, 3] = x
        done[i] = True
    return out


def skins(raw, G):
    """What each bone does to a point of the body at rest: (n, bones, 3, 4)."""
    rest = raw["rest"].copy()
    rest[:, :3, :3] = polar(rest[:, :3, :3])
    return (G @ np.linalg.inv(rest))[:, :, :3, :]


def seamless(G):
    """The end of a clip goes over into its beginning: of the first quarter the place is taken that is most like the end."""
    n = len(G)
    L = min(SEAM, n // 3)
    e = G[n - L:, :, :3, 3]
    s = min(range(0, max(1, (n - 2 * L) // 4)), key=lambda k: float(np.abs(G[k:k + L, :, :3, 3] - e).mean()) + 1e-5 * k)
    G = G[s:]
    n = len(G)
    out = G[:n - L].copy()
    for i in range(L):
        f = (i + 0.5) / L
        f = f * f * (3 - 2 * f)
        m = G[n - L + i] * (1 - f) + G[i] * f
        m[:, :3, :3] = polar(m[:, :3, :3])
        out[i] = m
    return out


def shape(raw, S):
    """The body's points under skin matrices S (bones, 3, 4)."""
    P = np.column_stack([raw["P"], np.ones(len(raw["P"]))])
    M = (S[raw["B"]] * raw["K"][:, :, None, None]).sum(1)
    return np.einsum("nij,nj->ni", M, P)


def settle(raw, S, walk=False):
    """On the spot: the soles on 0 for the most part of the time, the hips over the middle; what a walker goes ahead comes off (and is given back)."""
    n = len(S)
    hip = [str(x) for x in raw["names"]].index("Bip01 Pelvis")
    h = np.append(raw["rest"][hip][:3, 3], 1.0)
    c = np.einsum("nij,j->ni", S[:, hip], h)
    pace = 0.0
    if walk:
        pace = (c[-1, 2] - c[0, 2]) / ((n - 1) / FPS)
        S[:, :, 2, 3] -= (pace * np.arange(n) / FPS)[:, None]
        c = np.einsum("nij,j->ni", S[:, hip], h)
    low = np.array([shape(raw, S[k])[:, 1].min() for k in range(0, n, 5)])
    S[:, :, 1, 3] -= np.median(low)
    S[:, :, 0, 3] -= c[:, 0].mean()
    S[:, :, 2, 3] -= c[:, 2].mean()
    return pace


def tone(im, sat, light):
    im = im.astype(np.float32)
    g = im.mean(2, keepdims=True)
    return np.clip((g + (im - g) * sat) * light, 0, 255)


def picture(c):
    """(colour, bumps): 1024 x 1536, the body above, the head below on the left, cards of hair on its right."""
    import cv2
    d = os.path.join(SRC, "characters/rocketbox", c["who"], "Textures")
    f = {("head" if "_head_" in n else "opacity" if "_opacity_" in n else "body", n.rsplit("_", 1)[1][:-4]): os.path.join(d, n) for n in sorted(os.listdir(d))}
    col = np.full((1536, 1024, 4), 255, np.float32)
    nor = np.full((1536, 1024, 3), (255, 128, 128), np.float32)
    b = cv2.imread(f["body", "color"])
    b = cv2.resize(b, (1024, 1024), interpolation=cv2.INTER_AREA).astype(np.float32)
    for x0, y0, x1, y1 in c["plain"]:
        q = [int(v * 1024) for v in (x0, y0, x1, y1)]
        w = b[q[1]:q[3], q[0]:q[2]]
        base = cv2.medianBlur(b.astype(np.uint8), 5)
        k = np.median(w.reshape(-1, 3), 0)
        # what is printed is what is farther from the cloth's own colour than its folds
        far = np.abs(w - k).max(2)
        m = cv2.GaussianBlur(cv2.dilate((far > 22).astype(np.float32), np.ones((9, 9))), (0, 0), 3)[..., None]
        low = cv2.GaussianBlur(np.where(far[..., None] > 22, k, w).astype(np.float32), (0, 0), 6)
        grain = w - cv2.GaussianBlur(w, (0, 0), 2)
        b[q[1]:q[3], q[0]:q[2]] = w * (1 - m) + (low + 0.5 * np.clip(grain, -12, 12)) * m
        del base
    col[:1024, :, :3] = tone(b, *c["body"])
    col[1024:, :512, :3] = tone(cv2.resize(cv2.imread(f["head", "color"]), (512, 512), interpolation=cv2.INTER_AREA), *c["head"])
    if ("opacity", "color") in f:
        o = cv2.resize(cv2.imread(f["opacity", "color"], cv2.IMREAD_UNCHANGED), (512, 512), interpolation=cv2.INTER_AREA).astype(np.float32)
        col[1024:, 512:, :3] = tone(o[..., :3], *c["head"])
        col[1024:, 512:, 3] = o[..., 3] if o.shape[2] == 4 else 255
    nor[:1024] = cv2.resize(cv2.imread(f["body", "normal"]), (1024, 1024), interpolation=cv2.INTER_AREA)
    nor[1024:, :512] = cv2.resize(cv2.imread(f["head", "normal"]), (512, 512), interpolation=cv2.INTER_AREA)
    return col.astype(np.uint8), cv2.resize(nor, (512, 768), interpolation=cv2.INTER_AREA).astype(np.uint8)          # (nobody comes nearer to them than eight metres)


def place_uv(uv, kind):
    """Where a part's picture lies in the one picture (v downwards)."""
    u = np.clip(uv[:, 0] - np.floor(uv[:, 0] - 1e-6), 0.002, 0.998)
    v = np.clip(1.0 - (uv[:, 1] - np.floor(uv[:, 1] - 1e-6)), 0.002, 0.998)
    out = np.column_stack([u, v * 1024 / 1536])
    for k, x0 in ((1, 0.0), (2, 0.5)):
        m = kind == k
        out[m] = np.column_stack([x0 + u[m] * 0.5, (1024 + v[m] * 512) / 1536])
    return out


def tangents(P, N, uv, T):
    """Along u over the surface, and which way v runs (as Mesh.ARRAY_TANGENT wants them: x, y, z, sign)."""
    e1, e2 = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]
    d1, d2 = uv[T[:, 1]] - uv[T[:, 0]], uv[T[:, 2]] - uv[T[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(det) > 1e-12, 1.0 / np.where(np.abs(det) > 1e-12, det, 1.0), 0.0)[:, None]
    t = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * r
    b = (e2 * d1[:, :1] - e1 * d2[:, :1]) * r
    A, B = np.zeros_like(P), np.zeros_like(P)
    for k in range(3):
        np.add.at(A, T[:, k], t)
        np.add.at(B, T[:, k], b)
    A -= N * (A * N).sum(1, keepdims=True)
    L = np.linalg.norm(A, axis=1, keepdims=True)
    other = np.cross(N, np.where(np.abs(N[:, 1:2]) < 0.9, [[0, 1.0, 0]], [[1.0, 0, 0]]))
    A = np.where(L > 1e-9, A / np.maximum(L, 1e-9), other / np.maximum(np.linalg.norm(other, axis=1, keepdims=True), 1e-9))
    return np.column_stack([A, np.where((np.cross(N, A) * B).sum(1) < 0, 1.0, -1.0)])          # (v runs downwards in the picture: the bumps' green is up)


def build(raws, out):
    import cv2
    os.makedirs(out, exist_ok=True)
    clips = {}
    rows, at_row = [], 0
    blob, info = [], []
    off = 0

    def put(a):
        nonlocal off
        b = a.tobytes()
        blob.append(b)
        off += len(b)
    for c in CAST:
        raw = dict(np.load(os.path.join(raws, "raw_%s.npz" % c["who"])))
        names = [str(x) for x in raw["names"]]
        e = {"id": c["id"], "clips": {}, "at": list(c["at"]), "yaw": c["yaw"], "away": c["off"], "far": c.get("far", 120.0)}
        for what in ("does", "glad"):
            if not c[what]:
                continue
            if c[what] not in clips:
                clips[c[what]] = np.load(os.path.join(raws, "clip_%s.npz" % c[what]))
            k = clips[c[what]]
            S = skins(raw, seamless(fit(raw, k["G"], k["names"])) if what == "does" else fit(raw, k["G"], k["names"]))
            pace = settle(raw, S, "walk" in c[what])
            e["clips"][what] = {"row": at_row, "rows": len(S), "pace": round(float(pace), 3)}
            if what == "does":
                q = np.array([shape(raw, S[j])[:, 1].max() for j in range(0, len(S), 9)])
                e["high"] = round(float(q.max()), 3)
                hip = names.index("Bip01 Pelvis")
                hh = np.append(raw["rest"][hip][:3, 3], 1.0)
                if c[what].startswith("m_sit"):
                    # it sits on what its seat is on, its feet hang
                    seat = (raw["K"] * (raw["B"] == names.index("Bip01 Pelvis"))).sum(1) > 0.4
                    low = float(np.median([shape(raw, S[j])[seat, 1].min() for j in range(0, len(S), 9)]))
                    e["seat"] = round(low, 3)
                    e["at"][1] = round(c["at"][1] - low - 0.01, 3)
                e["hip"] = round(float(np.einsum("nij,j->ni", S[:, hip], hh)[:, 1].mean()), 3)
            rows.append(S.reshape(len(S), -1, 4).astype(np.float16))          # bones x 3 rows of 4
            at_row += len(S)
        head = np.array([1.0 if n == "Bip01 Head" or not n.startswith("Bip01") and "Head" in n else 0.0 for n in names])
        for i, p in enumerate(raw["parent"]):
            if p >= 0 and head[p] > 0:
                head[i] = 1.0
        head[names.index("Bip01 Neck")] = 0.5
        hw = (head[raw["B"]] * raw["K"]).sum(1)
        e["neck"] = names.index("Bip01 Neck")
        e["neck_at"] = [round(float(v), 4) for v in raw["rest"][e["neck"]][:3, 3]]
        order = raw["M"]
        uv = place_uv(raw["UV"], order)
        tri_kind = order[raw["T"][:, 0]]
        e["off"], e["n"], e["parts"] = off, len(raw["P"]), []
        put(raw["P"].astype("<f4"))
        put(raw["N"].astype("<f4"))
        put(uv.astype("<f4"))
        put(tangents(raw["P"], raw["N"], uv, raw["T"][:, [0, 2, 1]]).astype("<f4"))
        put(raw["B"].astype(np.uint8))
        w8 = np.round(raw["K"] * 255).astype(int)
        w8[:, 0] += 255 - w8.sum(1)
        put(w8.astype(np.uint8))
        put(np.repeat(np.round(hw * 255).astype(np.uint8)[:, None], 4, 1))
        for cards in (False, True):
            t = raw["T"][(tri_kind == 2) == cards][:, [0, 2, 1]]                # (the game's front is clockwise)
            e["parts"].append(len(t))
            put(t.astype("<i4"))
        while off % 4:
            put(np.zeros(1, np.uint8))
        info.append(e)
        a, b = picture(c)
        cv2.imwrite(os.path.join(out, "people_%s_a.png" % c["id"]), a)
        cv2.imwrite(os.path.join(out, "people_%s_n.png" % c["id"]), b)
        print(c["id"], e["n"], "points", sum(e["parts"]), "triangles", {k: v["rows"] for k, v in e["clips"].items()}, "high", e["high"], "hips", e["hip"])
    w = max(r.shape[1] for r in rows)
    R = np.concatenate([np.pad(r, ((0, 0), (0, w - r.shape[1]), (0, 0))) for r in rows])
    open(os.path.join(out, "people.bin"), "wb").write(b"".join(blob))
    open(os.path.join(out, "people_bones.bin"), "wb").write(R.astype("<f2").tobytes())
    json.dump({"fps": FPS, "width": int(w), "rows": int(len(R)), "people": info}, open(os.path.join(out, "people.json"), "w"), indent=1)
    print("people", len(info), "bones' picture", R.shape)


if __name__ == "__main__":
    build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(WORK, "people"), os.path.join(WORK, "out"))
