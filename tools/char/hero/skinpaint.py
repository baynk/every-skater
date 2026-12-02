#!/usr/bin/env python3
"""Stage 5b: textures for everything that is not simulated cloth: head, arms, shoes, beanie.

  .venv/bin/python -I tools/char/hero/skinpaint.py PRESET

Reads parts.npz, hat_lo.npz, shoe_lo.npz and the source maps; writes work/hero/<preset>/tex/{head,skin,shoes,hat}_*.png
and extra.npz (bind-pose hat and shoes, the trimmed head, and the arm atlas UVs).
Makers' marks on the scanned shoe and beanie are painted out and the shoe is recoloured.
"""
import glob, io, json, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse.csgraph import connected_components
import cv2
import scipy.sparse as sp_
import meshutil as M, collide, presets, hatfit, rigmath as R
preset = sys.argv[1]; P = presets.PRESETS[preset]
OUT = collide.init(preset); TEX = OUT + "/tex"; os.makedirs(TEX, exist_ok=True)
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
CH = ROOT + "/assets_src/characters"
D = np.load(OUT + "/parts.npz"); names = list(D["bones"])[:-3]; NB = len(names); ix = names.index
J = {n: D["J"][i] for i, n in enumerate(names)}
GB = {n: (D["GB_R"][i], D["GB_x"][i]) for i, n in enumerate(names)}
lin = lambda c: np.where(np.asarray(c, float) <= .04045, np.asarray(c, float) / 12.92, ((np.asarray(c, float) + .055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 0) ** (1 / 2.4) - .055)
hexc = lambda h: lin([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
smooth = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
ex = {}


def noise(shape, s, seed):
    r = np.random.default_rng(seed); n = ndimage.gaussian_filter(r.standard_normal(shape).astype(np.float32), s, mode="wrap"); return n / n.std()


def save(name, albedo=None, normal=None, orm=None):
    for k, a in (("albedo", albedo), ("normal", normal), ("orm", orm)):
        if a is not None:
            Image.fromarray(np.asarray(a, np.uint8)).save(f"{TEX}/{name}_{k}.png", compress_level=4)


def orm(ao, rough):
    return (np.stack([ao, rough, np.zeros_like(rough)], -1).clip(0, 1) * 255 + .5)


def texel_ao(v, n, f, uv, occ, size, maxd, rays=56, eps=.004):
    img, mask = M.raster(uv, f, np.c_[v, n], size)
    Pn = img[mask]; nn = Pn[:, 3:]; nn = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    a = np.ones((size, size)); a[mask] = M.ao(Pn[:, :3], nn, occ, rays=rays, maxd=maxd, eps=eps)
    a = M.dilate(a[..., None], mask)[..., 0]
    return ndimage.gaussian_filter(a, .6)


def detail_normal(nm, h, px_mm):
    """Add a height map (mm) to a tangent-space normal image (0..255)."""
    n = nm.astype(float) / 127.5 - 1
    gx = ndimage.sobel(h, 1) / 8 * px_mm; gy = -ndimage.sobel(h, 0) / 8 * px_mm
    z = np.maximum(n[..., 2:], .15)
    o = np.concatenate([n[..., :2] / z + np.stack([-gx, -gy], -1), np.ones_like(z)], -1); o /= np.linalg.norm(o, axis=-1, keepdims=True)
    return (o * .5 + .5) * 255 + .5


def to_bind(v, n, bone):
    Rb, xb = GB[bone]
    return (v - J[bone]) @ Rb.T + xb, n @ Rb.T


# ---------------------------------------------------------------- beanie: bind pose, and the scalp under it removed
hat = json.load(open(OUT + "/hat.json")); H = np.load(OUT + "/hat_lo.npz")
fit = np.load(OUT + "/head_fit.npz")


def snug(v, f):
    """The scanned cuff stands off the head, as it lay on a table: near the rim it is drawn in until it touches (rays from the
    middle outwards in the plane of the rim: the head's outermost wall against the knit's innermost)."""
    o_, A_ = hatfit.frame(hat); cy_ = np.array([0, hat.get("cy", 0), 0]); flat = lambda x: (x - o_) @ A_ - cy_
    keep_ = ~((np.abs(fit["v"][:, 0]) > .080) & (fit["v"][:, 2] < fit["eyes"][0][2] + .012)); hf_ = fit["f"][keep_[fit["f"]].all(1)]      # without the ears
    nt, ta = 144, -np.pi + np.arange(144) * 2 * np.pi / 144; hs_ = np.arange(-.012, .076, .004)

    def walls(x, f_, outer):
        a_, e1, e2 = x[f_[:, 0]], x[f_[:, 1]] - x[f_[:, 0]], x[f_[:, 2]] - x[f_[:, 0]]; out = np.full((nt, len(hs_)), np.nan)
        for i, t in enumerate(ta):
            d = np.array([np.cos(t), np.sin(t), 0]); h_ = np.cross(d, e2); det = (e1 * h_).sum(1); ok = np.abs(det) > 1e-14; iv = np.where(ok, 1 / np.where(ok, det, 1), 0)
            for k, z in enumerate(hs_):
                s_ = np.array([0, 0, z]) - a_; u = (s_ * h_).sum(1) * iv; q_ = np.cross(s_, e1); w = (q_ @ d) * iv; r_ = (e2 * q_).sum(1) * iv
                hit = ok & (u >= 0) & (w >= 0) & (u + w <= 1) & (r_ > .03)
                if hit.any():
                    out[i, k] = r_[hit].max() if outer else r_[hit].min()
        return out
    rh_, rb_ = walls(flat(fit["v"]), hf_, True), walls(flat(v), f, False)
    G_ = rb_ - rh_ - .0018; bad_ = ~np.isfinite(G_)
    near_ = ndimage.distance_transform_edt(bad_, return_indices=True, return_distances=False); G_ = G_[tuple(near_)]
    print("beanie off the head at the rim, mm, before: mean %.1f most %.1f" % (np.nanmean(G_[:, :9]) * 1000, np.nanmax(G_[:, :9]) * 1000))
    G_ = ndimage.gaussian_filter(np.clip(ndimage.percentile_filter(np.pad(G_, ((2, 2), (0, 0)), mode="wrap"), 35, (3, 3), mode="nearest")[2:-2], 0, .020), (2.0, 1.2), mode=("wrap", "nearest"))
    tb, rb, hb, q = hatfit.polar(v, hat)
    ti = ((tb - ta[0]) / (ta[1] - ta[0])) % nt; a = ti.astype(int) % nt; b = (a + 1) % nt; ft = ti - np.floor(ti); ui = np.clip((hb - hs_[0]) / .004, 0, len(hs_) - 1.001); c = ui.astype(int); fu = ui - c
    g_ = (G_[a, c] * (1 - ft) + G_[b, c] * ft) * (1 - fu) + (G_[a, c + 1] * (1 - ft) + G_[b, c + 1] * ft) * fu
    rim_ = np.interp(tb, np.r_[hat["ta"], hat["ta"][0] + 2 * np.pi], np.r_[hat["rim"], hat["rim"][0]]); ub = hb - rim_
    g_ *= smooth((.066 - ub) / .040)
    q2 = q.copy(); q2[:, :2] -= q2[:, :2] / np.maximum(rb, 1e-6)[:, None] * g_[:, None]; y = (q2 + cy_) @ A_.T + o_
    W2 = walls(flat(y), f, False); G2 = W2 - rh_
    print("   drawn in by mm: mean %.1f most %.1f; now off the head: 5/50/95 %%" % (g_[ub < .03].mean() * 1000, g_.max() * 1000), (np.nanpercentile(G2[:, 2:9], [5, 50, 95]) * 1000).round(1))
    near_ = ndimage.distance_transform_edt(~np.isfinite(W2), return_indices=True, return_distances=False); W2 = ndimage.gaussian_filter(W2[tuple(near_)], (.8, .8), mode=("wrap", "nearest"))

    def tuck(x):
        """What of the head (the tops of the ears) would stick out through the cuff is pressed flat under it."""
        t_, r_, h_, q_ = hatfit.polar(x, hat); ti = ((t_ - ta[0]) / (ta[1] - ta[0])) % nt; a = ti.astype(int) % nt; b = (a + 1) % nt; ft = ti - np.floor(ti)
        ui = np.clip((h_ - hs_[0]) / .004, 0, len(hs_) - 1.001); c = ui.astype(int); fu = ui - c
        w_ = np.minimum((W2[a, c] * (1 - ft) + W2[b, c] * ft) * (1 - fu) + (W2[a, c + 1] * (1 - ft) + W2[b, c + 1] * ft) * fu, np.minimum(np.minimum(W2[a, c], W2[b, c]), np.minimum(W2[a, c + 1], W2[b, c + 1])) + .0015) - .0010
        k_ = smooth((h_ - np.interp(t_, np.r_[hat["ta"], hat["ta"][0] + 2 * np.pi], np.r_[hat["rim"], hat["rim"][0]]) + .009) / .011) * np.minimum(r_ - w_, 0.05).clip(0)
        q_ = q_.copy(); q_[:, :2] -= q_[:, :2] / np.maximum(r_, 1e-6)[:, None] * k_[:, None]
        print("   head tucked in under the cuff at", int((k_ > 2e-4).sum()), "points, most %.1f mm" % (k_.max() * 1000))
        return (q_ + cy_) @ A_.T + o_
    return y, tuck


hat_rest, tuck = snug(H["v"], H["f"])
hv, hn = to_bind(hat_rest, H["n"], "Head")
ex.update(hat_v=hv, hat_n=hn, hat_f=H["f"], hat_uv=H["uv"])
Rb, xb = GB["Head"]; rest = (D["head_v"] - xb) @ Rb + J["Head"]                      # rigid part is exact; the neck is not needed here
high_ = D["head_v"][:, 2] > GB["Head"][1][2] + .02; tk_ = np.where(high_[:, None], tuck(rest), rest); head_v_ = D["head_v"] + (tk_ - rest) @ Rb.T; rest = tk_
th, r, h, _ = hatfit.polar(rest, hat)
rim = np.interp(th, np.r_[hat["ta"], hat["ta"][0] + 2 * np.pi], np.r_[hat["rim"], hat["rim"][0]])
under = (h > rim + .020) & (D["head_v"][:, 2] > 0)
keep = ~under[D["head_f"]].all(1); hf = D["head_f"][keep]
used = np.zeros(len(rest), bool); used[hf] = True; mp = np.cumsum(used) - 1
ex.update(head_v=head_v_[used], head_n=D["head_n"][used], head_f=mp[hf], head_uv=D["head_uv"][used], head_W=D["head_W"][used])
ex.update({k: D[k][used] for k in D.files if k.startswith(("head_m_", "head_mn_"))})
print("head under beanie removed:", len(D["head_f"]) - len(hf), "tris; left", len(hf))

# ---------------------------------------------------------------- eyelashes: a curled strip along each upper lid, that goes where the lid goes
hm = np.load(OUT + "/head_fit.npz"); lv, ln, lf, luv, lid = [], [], [], [], {"BlinkLeft": [], "BlinkRight": [], "LookDown": [], "LookUp": [], "Squint": [], "Wide": []}
ROWS = np.array([0, .3, .6, .85, 1.0]); SUB = 4
from scipy.sparse.csgraph import dijkstra
wl_ = M.weld_by_pos(hm["v"]); we_ = wl_[hm["f"]]; we_ = np.unique(np.sort(np.concatenate([we_[:, [0, 1]], we_[:, [1, 2]], we_[:, [2, 0]]]), 1), axis=0)
wp_ = np.zeros((wl_.max() + 1, 3)); wp_[wl_] = hm["v"]; wr_ = np.zeros(wl_.max() + 1, int); wr_[wl_] = np.arange(len(wl_))
wg_ = sp_.coo_matrix((np.linalg.norm(wp_[we_[:, 0]] - wp_[we_[:, 1]], axis=1) + 1e-6, (we_[:, 0], we_[:, 1])), (len(wp_), len(wp_))).tocsr()
for sd_, sg, eye_c in (("Left", 1, hm["eyes"][0]), ("Right", -1, hm["eyes"][1])):
    a_ = np.array(P["head"]["lash"]) * [sg, 1, 1] * .001 * P["head"]["scale"] + eye_c
    vi_ = [int(np.linalg.norm(hm["v"] - p, axis=1).argmin()) for p in a_]
    print(sd_, "lash roots off the marks by mm", (np.linalg.norm(hm["v"][vi_] - a_, axis=1) * 1000).round(2))
    way_ = [wl_[vi_[0]]]                                                              # from mark to mark along the mesh's own edges
    for a, b in zip(vi_[:-1], vi_[1:]):
        _, pr_ = dijkstra(wg_, directed=False, indices=wl_[a], return_predecessors=True); k = wl_[b]; back_ = []
        while k != wl_[a]:
            back_.append(k); k = pr_[k]
        way_ += back_[::-1]
    vi_ = [int(wr_[k]) for k in way_]; print("   along", len(vi_), "points")
    ts_ = np.linspace(0, len(vi_) - 1, (len(vi_) - 1) * SUB + 1); i0 = np.minimum(ts_.astype(int), len(vi_) - 2); fr_ = (ts_ - i0)[:, None]
    at_lid = lambda q: q[np.array(vi_)[i0]] * (1 - fr_) + q[np.array(vi_)[i0 + 1]] * fr_
    rt_ = at_lid(hm["v"]); u_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rt_, axis=0), axis=1))]; u_ /= u_[-1]
    length = .0082 * np.clip(.35 + 1.5 * u_, 0, 1) * np.clip((1.02 - u_) / .10, .4, 1)
    out_ = rt_ - (eye_c + [0, .004, 0]); out_[:, 2] *= .35; out_ /= np.linalg.norm(out_, axis=1, keepdims=True)
    side_ = np.array([sg * 1.0, 0, 0]); fan = (np.interp(u_, [0, .35, .7, 1], [-.35, -.05, .25, .75]))[:, None]
    dir_ = out_ + side_ * fan; dir_ /= np.linalg.norm(dir_, axis=1, keepdims=True)
    base = sum(len(x) for x in lv); n_ = len(ts_); R_ = len(ROWS)
    pos = np.stack([rt_ + (dir_ * (r - .12 * r * r) + np.array([0, 0, 1.0]) * (-.22 * r + .62 * r * r)) * length[:, None] for r in ROWS], 1)      # n, rows, 3
    lv.append(pos.reshape(-1, 3)); up_ = np.cross(np.gradient(rt_, axis=0), dir_) * sg; up_ /= np.linalg.norm(up_, axis=1, keepdims=True); up_ *= np.sign(up_[:, 2:3] + 1e-9)
    ln.append(np.repeat(up_[:, None], R_, 1).reshape(-1, 3)); luv.append(np.stack([np.repeat(u_[:, None], R_, 1), np.repeat(ROWS[None], n_, 0)], -1).reshape(-1, 2))
    q_ = base + np.arange(n_ * R_).reshape(n_, R_)
    for a in range(n_ - 1):
        for b in range(R_ - 1):
            lf += [(q_[a, b], q_[a + 1, b], q_[a + 1, b + 1]), (q_[a, b], q_[a + 1, b + 1], q_[a, b + 1])]
    for k in lid:
        mv = at_lid(hm["s_" + k]); turn = np.arctan2(mv[:, 2], .019)                   # the lid rolls over the eyeball: the lash turns with it
        rel = pos - rt_[:, None]; c_, s_ = np.cos(turn)[:, None], np.sin(turn)[:, None]
        rl = np.stack([rel[..., 0], rel[..., 1] * c_ + rel[..., 2] * s_, -rel[..., 1] * s_ + rel[..., 2] * c_], -1)
        lid[k].append((mv[:, None] + rl - rel).reshape(-1, 3))
lv, ln = to_bind(np.concatenate(lv), np.concatenate(ln), "Head")
ex.update(lash_v=lv, lash_n=ln, lash_f=np.array(lf), lash_uv=np.concatenate(luv))
ex["lash_W"] = np.zeros((len(lv), len(names) + 3)); ex["lash_W"][:, ix("Head")] = 1
for k in lid:
    ex["lash_m_" + k] = np.concatenate(lid[k]) @ GB["Head"][0].T; ex["lash_mn_" + k] = np.zeros_like(lv)
rg_ = np.random.default_rng(11); LW, LH = 2048, 512; cov = np.zeros((LH, LW), np.float32)                    # v upwards: roots at the bottom of the picture
for k in range(96):
    x0_ = (k + .5 + rg_.normal(0, .33)) / 96; ln_ = np.clip(rg_.normal(.86, .12), .45, 1.0); lean = rg_.normal(0, .010) - .006 * ((k // 3) % 2)          # they stand in small groups
    tt_ = np.linspace(0, 1, 90); px = (x0_ + lean * tt_ ** 1.6 + .004 * np.sin(tt_ * 3 + k) * tt_) * LW; py = LH - 2 - tt_ * ln_ * (LH - 10)
    for a in range(89):
        cv2.line(cov, (int(px[a] * 16), int(py[a] * 16)), (int(px[a + 1] * 16), int(py[a + 1] * 16)), 1.0, int(round(np.interp(tt_[a], [0, .3, .8, 1], [9, 8, 4, 2]))), cv2.LINE_AA, 4)
cov = ndimage.gaussian_filter(cov, 1.0); cov[-14:] = np.maximum(cov[-14:], .55)                              # at the root a thin dark line
edge_ = smooth(np.minimum(np.arange(LW), LW - 1 - np.arange(LW)) / 60.0); cov *= edge_
img_ = np.zeros((LH, LW, 4), np.uint8); img_[..., :3] = (22, 17, 14); img_[..., 3] = (np.clip(cov, 0, 1) * 255 + .5).astype(np.uint8)
Image.fromarray(img_).save(TEX + "/lash_albedo.png")

# ---------------------------------------------------------------- shoes: bind pose, weights
S = np.load(OUT + "/shoe_lo.npz"); sv, sn, sf, suv, sW = [], [], [], [], []
k = 0
for s, sg in (("Right", 1), ("Left", -1)):
    v = S["v"] * [sg, 1, 1]; n = S["n"] * [sg, 1, 1]; f = S["f"] if sg == 1 else S["f"][:, ::-1]
    foot, toe = J[s + "Foot"], J[s + "Toes"]
    ax = toe - foot; ax[2] = 0; ax /= np.linalg.norm(ax)
    t = smooth((((v - toe) @ ax) + .020) / .055)
    W = np.zeros((len(v), len(names) + 3)); W[:, ix(s + "Toes")] = t; W[:, ix(s + "Foot")] = 1 - t
    x, nn = to_bind(v, n, s + "Foot")
    sv.append(x); sn.append(nn); sf.append(f + k); suv.append(S["uv"]); sW.append(W); k += len(v)
ex.update(shoes_v=np.concatenate(sv), shoes_n=np.concatenate(sn), shoes_f=np.concatenate(sf), shoes_uv=np.concatenate(suv), shoes_W=np.concatenate(sW))
ex["hat_W"] = np.zeros((len(hv), len(names) + 3)); ex["hat_W"][:, ix("Head")] = 1

occ = [(D["trousers_occ_v"], D["trousers_occ_f"]), (D["tshirt_occ_v"], D["tshirt_occ_f"]), (ex["head_v"], ex["head_f"]), (D["skin_v"], D["skin_f"]), (hv, H["f"]), (ex["shoes_v"], ex["shoes_f"])]

# ---------------------------------------------------------------- head
T = f"{CH}/rocketbox/Male_Adult_04/Textures/m006_head_"
hc = np.asarray(Image.open(T + "color.png").convert("RGB")); hnm = np.asarray(Image.open(T + "normal.png").convert("RGB")); hs = np.asarray(Image.open(T + "specular.png").convert("RGB")).astype(float).mean(-1) / 255
L = lin(hc / 255.0)
# what the shirt covers in the bind pose comes into view when the collar slides: only a soft hint of it is painted
shirt = [(D["tshirt_occ_v"], D["tshirt_occ_f"])]
soft = lambda a, lo, s_: lo + (1 - lo) * ndimage.gaussian_filter(a, s_)
ao = texel_ao(ex["head_v"], ex["head_n"], ex["head_f"], ex["head_uv"], [(ex["head_v"], ex["head_f"]), (hv, H["f"])], 512, .055)
ao = ao * soft(texel_ao(ex["head_v"], ex["head_n"], ex["head_f"], ex["head_uv"], shirt, 512, .055), .72, 9)
ao = cv2.resize(ao, (2048, 2048), interpolation=cv2.INTER_CUBIC)
eye = np.zeros((2048, 2048), bool); eye[1720:, 400:720] = True                       # eyeball island
teeth = np.zeros((2048, 2048), bool); teeth[1200:, :400] = True
rough = np.clip(.66 - .85 * hs, .36, .72) + .015 * noise((2048, 2048), 1.2, 1)
lum = L.mean(-1); hairy = smooth((.055 - lum) / .04); rough = rough * (1 - hairy) + .72 * hairy
rough[eye] = .12; rough[teeth] = .35
head_rough = rough
ao2 = np.clip(.25 + .75 * ao, 0, 1); ao2[eye | teeth] = .85
Lh = L * (1 - .25 * (1 - ao2[..., None]))
# the nape: the photograph's smudged strands give way to cropped hair that thins out into the neck, hair by hair
rp, rm = M.raster(ex["head_uv"], ex["head_f"], rest[used], 2048); rp = rp.astype(np.float32)
eyes_ = fit["eyes"]; zl = eyes_[0][2] - P["head"]["nape"]; yc = eyes_[0][1] + .085
az = np.arctan2(rp[..., 0], rp[..., 1] - yc); arc = az * .062; back = smooth((np.radians(98) - np.abs(az)) / np.radians(22)) * smooth((rp[..., 1] - yc - .004) / .012)
line = zl + .006 + .016 * np.clip(np.abs(az) / np.radians(80), 0, 1) ** 2; hz = rp[..., 2] - line
gr = np.random.default_rng(5); NA, NZ = 2400, 800
nz_ = ndimage.gaussian_filter(gr.standard_normal((NZ, NA)).astype(np.float32), (2.6, .75), mode="wrap"); nz_ /= nz_.std(); broad_ = ndimage.gaussian_filter(gr.standard_normal((NZ, NA)).astype(np.float32), (26, 34), mode="wrap"); broad_ /= broad_.std()
ia = ((arc + .12) / .24 * NA + hz / .08 * NZ * .12).astype(int) % NA; iz = ((hz + .04) / .08 * NZ).astype(int) % NZ         # the strands lean a little
dens = smooth((hz + .010 + .0025 * broad_[iz, ia]) / .030)
hairs = smooth((nz_[iz, ia] + 3.2 * dens - 1.9) / 1.1) * smooth(dens / .06)
zone = back * smooth((hz + .060) / .020) * smooth((.026 - hz) / .012) * rm
nb_ = rm & (hz < -.028) & (hz > -.050) & (np.abs(az) < np.radians(60)); neck_c = np.median(Lh[nb_], 0); hb_ = rm & (hz > .02) & (hz < .05) & (np.abs(az) < np.radians(60)); hair_c = np.percentile(Lh[hb_].reshape(-1, 3), 45, axis=0)
smoothskin = np.stack([ndimage.gaussian_filter(Lh[..., c], 28) for c in range(3)], -1); clean = smooth((-.012 - hz) / .02)[..., None]         # far below, the photograph's own broad colour
skin_c = neck_c * (1 - clean) + smoothskin * clean; skin_c = skin_c * (1 + .035 * noise((2048, 2048), 2.0, 31)[..., None] + .03 * noise((2048, 2048), 14, 32)[..., None]) * (1 - .42 * dens)[..., None]
faded = skin_c * (1 - hairs[..., None]) + hair_c * (.75 + .5 * np.clip(nz_[iz, ia] * .3 + .5, 0, 1))[..., None] * hairs[..., None]
below = smooth((-hz - .016) / .014); zone2 = zone * (1 - .55 * below)                                          # under the fade mostly the photograph, its dark strands gone
Lh = Lh * (1 - zone2[..., None]) + faded * zone2[..., None]
hnm = (hnm.astype(float) * (1 - .6 * zone[..., None]) + np.array([127.5, 127.5, 255]) * .6 * zone[..., None]); rough = rough * (1 - zone) + (.56 + .16 * hairs) * zone
Lh, hnm, rough, ao2 = (M.dilate(np.asarray(x, np.float32), rm, 10) for x in (Lh, hnm, rough, ao2))                       # nothing of the old hair just outside the seams
save("head", srgb(np.clip(Lh, 0, 1)) * 255 + .5, hnm, orm(ao2, rough))
ref = np.concatenate([L[1340:1480, 800:1250].reshape(-1, 3), L[1010:1110, 120:420].reshape(-1, 3)])
ref = ref[ref.sum(1) > .15]; skin_mean = np.median(ref, 0)
print("neck skin (sRGB)", (srgb(skin_mean) * 255).round())

# ---------------------------------------------------------------- arms, hands, waistband strip, socks: own atlas
SIZE = 2048
f, uv, kind, rst = D["skin_f"], D["skin_mhuv"], D["skin_kind"], D["skin_rest"]
n = len(uv); e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]]])
import scipy.sparse as sp
nc, lab = connected_components(sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)
islands = []
for c in range(nc):
    m = np.where(lab == c)[0]; q = uv[m]; kd = int(kind[m][0])
    islands.append(dict(i=m, kind=kd, mn=q.min(0), mx=q.max(0), x=rst[m][:, 0].mean()))
sc = {0: 1.66, 1: 1.0, 2: 1.0, 3: 1.5}
order = sorted(range(nc), key=lambda c: (islands[c]["kind"], -(islands[c]["mx"] - islands[c]["mn"])[1]))
nuv = np.zeros_like(uv); x = y = 10; rowh = 0; place = {}
for c in order:
    I = islands[c]; w, hh = (I["mx"] - I["mn"]) * 2048 * sc[I["kind"]]
    if x + w + 10 > SIZE:
        x = 10; y += rowh + 14; rowh = 0
    place[c] = (x, y, w, hh); rowh = max(rowh, hh)
    nuv[I["i"], 0] = (x + (uv[I["i"], 0] - I["mn"][0]) * 2048 * sc[I["kind"]]) / SIZE
    nuv[I["i"], 1] = 1 - (y + (I["mx"][1] - uv[I["i"], 1]) * 2048 * sc[I["kind"]]) / SIZE
    x += w + 14
assert y + rowh < SIZE, "skin atlas too small"
ex["skin_uv"] = nuv
sk = P.get("skin", {})
src = np.asarray(Image.open(f"{CH}/mh_data/skins/{sk.get('diffuse', 'young_african_male/young_darkskinned_male_diffuse.png')}").convert("RGB"))
srn = np.asarray(Image.open(glob.glob(f"{CH}/mh_data/skins/mindfront_skin_male_african_middleage/*NRM*.png")[0]).convert("RGB").resize((2048, 2048), Image.LANCZOS))
if src.shape[0] != 2048:
    src = cv2.resize(src, (2048, 2048), interpolation=cv2.INTER_AREA)
bg = np.zeros((SIZE, SIZE, 3), np.uint8); A = bg.copy(); Nn = np.zeros((SIZE, SIZE, 3), np.uint8) + np.array([128, 128, 255], np.uint8)
for c, (x, y, w, hh) in place.items():
    I = islands[c]; s = sc[I["kind"]]; pad = 6
    sx, sy = I["mn"][0] * 2048, (1 - I["mx"][1]) * 2048
    X, Y = np.meshgrid(np.arange(int(x) - pad, int(x + w) + pad + 2), np.arange(int(y) - pad, int(y + hh) + pad + 2))
    mx = ((X + .5 - x) / s + sx - .5).astype(np.float32); my = ((Y + .5 - y) / s + sy - .5).astype(np.float32)
    ok = (X >= 0) & (Y >= 0) & (X < SIZE) & (Y < SIZE)
    a = cv2.remap(src, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT); b = cv2.remap(srn, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    A[Y[ok], X[ok]] = a[ok]; Nn[Y[ok], X[ok]] = b[ok]
img, mask = M.raster(nuv, f, np.c_[kind.astype(float), rst, D["skin_v"], D["skin_n"]], SIZE)
K = np.where(mask, np.rint(img[..., 0]).astype(int), -1); rx = img[..., 1:4]
# the painted skin takes the head's colour: match the back of the forearm to the neck, keep the light and shade of the source
La = lin(A / 255.0); arm = K == 0
isl_mean = np.median(La[arm], 0)
lum_ = lambda c: c @ np.array([.2126, .7152, .0722])
l = np.maximum(lum_(La), 1e-4) / lum_(isl_mean); ll = np.log(M.dilate(l[..., None], arm, 40)[..., 0])
broad = ndimage.gaussian_filter(ll, 14); fine = ll - broad
chroma = np.maximum(La, 1e-4) / np.maximum(lum_(La), 1e-4)[..., None] / (isl_mean / lum_(isl_mean))
l2 = np.exp(np.clip(broad * sk.get("broad", .50), -.5, .55) + fine * sk.get("fine", .85))
Lo = skin_mean * l2[..., None] * np.clip(chroma, .55, 1.8) ** sk.get("chroma", .55)
Lo = Lo * (1 + .02 * noise((SIZE, SIZE), 2.2, 3)[..., None] + .025 * noise((SIZE, SIZE), 24, 4)[..., None])
Lo = np.minimum(Lo, .72)
rough = np.full((SIZE, SIZE), .56) + .02 * noise((SIZE, SIZE), 1.5, 5); hgt = .035 * noise((SIZE, SIZE), 1.4, 6)
# waistband strip: skin above, elastic boxer band, dark cotton below
_, ztop = collide.trouser_kw(preset, collide.Collider().at({}))
zz = rx[..., 2]; band = K == 2
wb = smooth((zz - (ztop - .012)) / .002) * smooth((ztop + .022 - zz) / .002) * band; low = band & (zz < ztop - .012)
rb = np.sin(zz * 2 * np.pi / .0022) * .5 + .5
Lo = np.where(band[..., None], Lo * (1 - wb[..., None]) + (hexc("#2b2b2e") * (.8 + .4 * rb[..., None])) * wb[..., None], Lo); Lo[low] = hexc("#26272b")
rough = np.where(band & (zz < ztop + .022), .9, rough); hgt = np.where(wb > .5, .25 * rb, hgt)
# socks: ribbed
sock = K == 3; ang = np.zeros((SIZE, SIZE))
for s, sg in (("Left", 1), ("Right", -1)):
    m = sock & (rx[..., 0] * sg > 0); ank = J[s + "Foot"]; kne = J[s + "LowerLeg"]
    tt = (rx[m][:, 2] - ank[2]) / (kne[2] - ank[2]); cx = ank + (kne - ank) * tt[:, None]
    ang[m] = np.arctan2(rx[m][:, 1] - cx[:, 1], rx[m][:, 0] - cx[:, 0])
rib = .5 + .5 * np.sin(ang * 44)
sc_ = hexc(P.get("sock", "#d8d3c8"))
Lo = np.where(sock[..., None], sc_ * (.72 + .30 * rib[..., None]) * (1 + .04 * noise((SIZE, SIZE), 1.0, 8)[..., None]), Lo)
rough = np.where(sock, .95, rough); hgt = np.where(sock, .5 * rib, hgt)
Nn = np.where((sock | low)[..., None], np.array([128, 128, 255], np.uint8), Nn)
k_ = sk.get("normal", .55)
Nn = (np.concatenate([(Nn[..., :2].astype(float) - 127.5) * k_ + 127.5, Nn[..., 2:].astype(float)], -1)).clip(0, 255)
Nf = detail_normal(Nn, M.dilate(hgt[..., None], mask, 8)[..., 0], 1.6)
aos = texel_ao(D["skin_v"], D["skin_n"], f, nuv, [(D["skin_v"], D["skin_f"])], 512, .06) * soft(texel_ao(D["skin_v"], D["skin_n"], f, nuv, [(D["trousers_occ_v"], D["trousers_occ_f"]), *shirt, (ex["shoes_v"], ex["shoes_f"])], 512, .06), .55, 7)
aos = np.clip(.2 + .8 * cv2.resize(aos, (SIZE, SIZE), interpolation=cv2.INTER_CUBIC), 0, 1)
# the shoulders seen down the collar lie just under the neck of the head mesh: near it they take the neck's own colour and roughness,
# are not darkened by the neck lying on top of them, and are as smooth as it is, so the edge between the two skins cannot be seen
yk = K == 1
if yk.any():
    hv_, hf_, huv_ = ex["head_v"], ex["head_f"], ex["head_uv"]
    hn_ = np.cross(hv_[hf_[:, 1]] - hv_[hf_[:, 0]], hv_[hf_[:, 2]] - hv_[hf_[:, 0]]); ok = (np.linalg.norm(hn_, axis=1) > 1e-9) & (hv_[hf_].mean(1)[:, 2] < J["Head"][2] + .02)
    tri = hf_[ok]; w_ = np.array([(a_, b_, 8 - a_ - b_) for a_ in range(9) for b_ in range(9 - a_)]) / 8.0
    pts = np.einsum("kc,tcj->tkj", w_, hv_[tri]).reshape(-1, 3); puv = np.einsum("kc,tcj->tkj", w_, huv_[tri]).reshape(-1, 2)
    Ls_ = np.stack([ndimage.gaussian_filter(L[..., c], 9) for c in range(3)], -1)
    def at_(im, q):
        X_ = np.clip((q[:, 0] * 2048).astype(int), 0, 2047); Y_ = np.clip(((1 - q[:, 1]) * 2048).astype(int), 0, 2047); return im[Y_, X_]
    from scipy.spatial import cKDTree
    d_, i_ = cKDTree(pts).query(img[yk][:, 4:7], k=8); ww = 1 / (d_ + .0015) ** 2; ww /= ww.sum(1, keepdims=True)
    nc_ = (at_(Ls_, puv[i_].reshape(-1, 2)).reshape(*i_.shape, 3) * ww[..., None]).sum(1); nr_ = (at_(head_rough, puv[i_].reshape(-1, 2)).reshape(i_.shape) * ww).sum(1)
    k1 = smooth(1 - (d_[:, 0] - .012) / .05)
    Lo[yk] = Lo[yk] * (1 - k1[:, None]) + nc_ * k1[:, None]; rough[yk] = rough[yk] * (1 - k1) + nr_ * k1
    Nf[yk] = Nf[yk] * (1 - k1[:, None]) + np.array([127.5, 127.5, 255]) * k1[:, None]
    aos[yk] = .80; Lo[yk] *= .95
save("skin", srgb(M.dilate(np.clip(Lo, 0, 1), mask, 16)) * 255 + .5, M.dilate(Nf, mask, 16), orm(aos, M.dilate(rough[..., None], mask, 16)[..., 0]))

# ---------------------------------------------------------------- shoes
b = open(glob.glob(f"{CH}/objaverse/shoe_ecco_inciprocal/*.glb")[0], "rb").read(); nj = struct.unpack("<I", b[12:16])[0]; gj = json.loads(b[20:20 + nj]); B = b[28 + nj:]


def gl_img(i):
    bv = gj["bufferViews"][gj["images"][i]["bufferView"]]; o = bv.get("byteOffset", 0); return Image.open(io.BytesIO(B[o:o + bv["byteLength"]]))


dif = np.asarray(gl_img(0).convert("RGB")).copy(); sg_ = np.asarray(gl_img(1).convert("RGBA")).astype(float) / 255; nm = np.asarray(gl_img(2).convert("RGB")).copy(); occm = np.asarray(gl_img(3).convert("L")).astype(float) / 255
# maker's marks: (x0, y0, x1, y1), what to do
mk = np.zeros((1024, 1024), np.uint8)
for x0, y0, x1, y1 in ((272, 346, 344, 392), (508, 306, 556, 360)):
    mk[y0:y1, x0:x1] = 255
src_patch = dif.copy()
for (x0, y0, x1, y1), (dx, dy) in (((270, 344, 346, 394), (28, 62)), ((736, 184, 840, 296), (-58, 60))):
    w_ = np.zeros((1024, 1024)); w_[y0:y1, x0:x1] = 1; w_ = ndimage.gaussian_filter(w_, 3)[..., None] if True else w_
    for im in (dif, nm):
        sh = np.roll(im, (-dy, -dx), (0, 1)).astype(float)
        im[:] = (im * (1 - np.clip(w_ * 1.6, 0, 1)) + sh * np.clip(w_ * 1.6, 0, 1)).astype(np.uint8)
sh = np.roll(sg_, (-62, -28), (0, 1)); sg_[344:394, 270:346] = sh[344:394, 270:346]
occm = occm.copy(); sh = np.roll(occm, (-62, -28), (0, 1)); occm[344:394, 270:346] = sh[344:394, 270:346]
so, sg2 = np.roll(occm, (-60, 58), (0, 1)), np.roll(sg_, (-60, 58), (0, 1)); occm[184:296, 736:840] = so[184:296, 736:840]; sg_[184:296, 736:840] = sg2[184:296, 736:840]
occm[960:, :270] = 1; sg_[960:, :270] = np.median(sg_[900:950, :200].reshape(-1, 4), 0); sg_[470:806, 104:392] = np.median(sg_[470:806, 104:392].reshape(-1, 4), 0); occm[470:806, 104:392] = ndimage.gaussian_filter(occm[470:806, 104:392], 9)
for x0, y0, x1, y1 in ((500, 300, 560, 365), (20, 870, 90, 940), (0, 970, 262, 1024)):
    dif[y0:y1, x0:x1] = (6, 7, 6); nm[y0:y1, x0:x1] = (128, 128, 255)
ins = (slice(470, 806), slice(104, 392)); sub = dif[ins]; bright = sub.mean(-1) > 78; sub[bright] = np.median(sub[~bright & (sub.mean(-1) > 30)], 0)
L = lin(dif / 255.0)
mxc, mnc = L.max(-1), L.min(-1); sat = (mxc - mnc) / np.maximum(mxc, 1e-4)
red = smooth((sat - .42) / .25) * smooth((L[..., 0] / np.maximum(L[..., 2], 1e-4) - 1.7) / 1.0)
red = ndimage.gaussian_filter(red, .8)
lumL = L @ [.3, .55, .15]
lm = np.median(lumL[red > .8]); rel = np.clip(lumL / lm, .2, 4)
sh_ = P.get("shoe", {})
leather = hexc(sh_.get("upper", "#242326"))[None, None] * np.clip(rel, .35, 2.2)[..., None] ** .8
tan = smooth((L[..., 0] - .16) / .12) * red                                             # tongue tab and stitching on the scan
leather = leather * (1 - .6 * tan[..., None]) + hexc(sh_.get("stitch", "#8d8880")) * .6 * tan[..., None]
hi = np.clip((rel - ndimage.gaussian_filter(rel, 2.0)) * 2.2, 0, 1) * red
leather = leather * (1 - .5 * hi[..., None]) + hexc(sh_.get("stitch", "#8d8880")) * .5 * hi[..., None]
white = smooth((mnc - .25) / .2)
fac = .604
Ls = L * fac
Ls = Ls * (1 - white[..., None]) + Ls * np.array([1.18, 1.16, 1.10]) * white[..., None]
out = Ls * (1 - red[..., None]) + leather * red[..., None]
dark = smooth((.02 - mxc) / .015); out = out * (1 - dark[..., None]) + hexc("#17171a") * dark[..., None] * .9 + out * dark[..., None] * .1
out *= (1 + .04 * noise((1024, 1024), .8, 21) * red)[..., None]
dirt = smooth(.1 + .5 * noise((1024, 1024), 14, 22)) * white; out = out * (1 - .16 * dirt[..., None]) + hexc("#7b7264") * .16 * dirt[..., None]
rg = np.clip(1 - sg_[..., 3], .35, .95); rg = rg * (1 - red) + np.clip(.80 + .04 * noise((1024, 1024), .9, 23), .6, .95) * red; rg = np.where(white > .5, np.clip(rg, .62, .9), rg)
aosh = texel_ao(ex["shoes_v"], ex["shoes_n"], ex["shoes_f"], ex["shoes_uv"], occ, 512, .05)
aosh = cv2.resize(aosh, (1024, 1024), interpolation=cv2.INTER_CUBIC)
save("shoes", srgb(np.clip(out, 0, 1)) * 255 + .5, nm, orm(np.clip(occm, 0, 1) * np.clip(.35 + .65 * aosh, 0, 1), rg))

# ---------------------------------------------------------------- beanie ORM (albedo and normal were baked from the scan)
ha = np.asarray(Image.open(TEX + "/hat_albedo.png").convert("RGB")); s = ha.shape[0]
hl = lin(ha / 255.0)
# where the maker's label was blanked: knit again, and our own small cotton tab sewn on it
dark_ = np.abs(hl - np.array(P["hat"]["label_rgb"])).max(-1) < .004; dark_ = ndimage.binary_dilation(ndimage.binary_opening(dark_, iterations=2), iterations=4)
full_ = (hl.sum(-1) > .02) & ~dark_; wsum = ndimage.gaussian_filter(full_.astype(float), 18); knit = np.stack([ndimage.gaussian_filter(hl[..., c] * full_, 18) for c in range(3)], -1) / np.maximum(wsum, 1e-3)[..., None]
hl = np.where(dark_[..., None], knit * (1 + .10 * noise((s, s), .9, 51)[..., None]), hl)
tab = P["hat"].get("tab")
if tab:
    # where the maker's label was, on the outside of the cuff: the dark texels' places, on the side that faces forward
    hp, hm_ = M.raster(H["uv"], H["f"], np.c_[hv, hn], s)
    lab_, nl_ = ndimage.label(dark_ & hm_); sizes_ = ndimage.sum(np.ones_like(lab_), lab_, range(1, nl_ + 1)); big_ = lab_ == 1 + int(np.argmax(sizes_ * np.array([max(-hp[lab_ == k + 1][:, 4].mean(), 0) for k in range(nl_)])))
    c_ = np.median(hp[big_][:, :3], axis=0); n_ = hp[big_][:, 3:].mean(0); n_ /= np.linalg.norm(n_)
    rt_ = np.cross(n_, [0, 0, 1.0]); rt_ = rt_ / np.linalg.norm(rt_) * (-1 if rt_[0] > 0 else 1); up_ = np.cross(rt_, n_); up_ = up_ * (1 if up_[2] > 0 else -1)      # read from in front: his right is the left of the word
    print("beanie tab at", c_.round(4), "faces", n_.round(2), "reads towards", rt_.round(2) * -1, "label there mm", (np.ptp(hp[big_][:, :3], axis=0) * 1000).round(0))
    nx, ny = 17, 8; gs, gt = np.meshgrid(np.linspace(-.5, .5, nx), np.linspace(-.5, .5, ny)); t_ = H["f"]; A_, E1, E2 = hv[t_[:, 0]], hv[t_[:, 1]] - hv[t_[:, 0]], hv[t_[:, 2]] - hv[t_[:, 0]]

    def drop_(o, d):                                                              # the first bit of hat a point meets on its way in
        h_ = np.cross(d, E2); det = (E1 * h_).sum(1); ok = np.abs(det) > 1e-12; iv = np.where(ok, 1 / np.where(ok, det, 1), 0); s_ = o - A_; u = (s_ * h_).sum(1) * iv; q = np.cross(s_, E1); w = (q @ d) * iv; k = (E2 * q).sum(1) * iv
        hit = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6) & (k > 0); m = np.where(hit, k, 9.0).argmin(); assert hit.any(), "the tab hangs over the edge of the hat"
        nn = hn[t_[m, 0]] * (1 - u[m] - w[m]) + hn[t_[m, 1]] * u[m] + hn[t_[m, 2]] * w[m]; return np.r_[o + d * k[m], nn / np.linalg.norm(nn)]
    # laid on by distance along the cuff: the steps to left and right follow the surface
    col_ = {}
    for sg_2 in (1, -1):
        p_, nn_ = drop_(c_ + n_ * .02, -n_)[:3], n_
        for a in range(nx // 2 + 1):
            col_[nx // 2 + sg_2 * a] = (p_, nn_)
            dirn = np.cross(up_, nn_); dirn = dirn / np.linalg.norm(dirn) * sg_2 * np.sign(dirn @ -rt_); q_ = drop_(p_ + dirn * tab["size"][0] / (nx - 1) + nn_ * .015, -nn_); p_, nn_ = q_[:3], q_[3:]
    tv_, tn_ = np.zeros((ny, nx, 3)), np.zeros((ny, nx, 3))
    for a in range(nx):
        for b in range(ny):
            p_, nn_ = col_[a]; q_ = drop_(p_ + up_ * gt[b, a] * tab["size"][1] + nn_ * .012, -nn_); tv_[b, a], tn_[b, a] = q_[:3], q_[3:]
    tv_ = np.stack([ndimage.gaussian_filter(tv_[..., c], .8, mode="nearest") for c in range(3)], -1); tn_ = np.stack([ndimage.gaussian_filter(tn_[..., c], 1.2, mode="nearest") for c in range(3)], -1); tn_ /= np.linalg.norm(tn_, axis=-1, keepdims=True)
    rimd = np.minimum(np.minimum(gs + .5, .5 - gs) * tab["size"][0], np.minimum(gt + .5, .5 - gt) * tab["size"][1])
    tv_ = tv_ + tn_ * (.0005 + .0012 * smooth(rimd / .0016) - .0004 * smooth((np.abs(gs) - .40) / .08))[..., None]
    idx_ = np.arange(nx * ny).reshape(ny, nx); tf_ = [t for a in range(ny - 1) for b in range(nx - 1) for t in ((idx_[a, b], idx_[a, b + 1], idx_[a + 1, b + 1]), (idx_[a, b], idx_[a + 1, b + 1], idx_[a + 1, b]))]
    tf_ = np.array(tf_); tv_, tn_ = tv_.reshape(-1, 3), tn_.reshape(-1, 3)
    if (np.cross(tv_[tf_[0][1]] - tv_[tf_[0][0]], tv_[tf_[0][2]] - tv_[tf_[0][0]]) @ tn_[tf_[0][0]]) < 0:
        tf_ = tf_[:, ::-1]
    ex.update(tab_v=tv_, tab_n=tn_, tab_f=tf_, tab_uv=np.c_[gs.ravel() + .5, gt.ravel() + .5]); ex["tab_W"] = np.zeros((len(tv_), len(names) + 3)); ex["tab_W"][:, ix("Head")] = 1
    from PIL import ImageDraw, ImageFont
    tw, th_ = 1024, int(round(1024 * tab["size"][1] / tab["size"][0] / 4)) * 4; pic = Image.new("L", (tw * 2, th_ * 2), 0); dr = ImageDraw.Draw(pic); fnt = ImageFont.truetype(ROOT + "/assets_src/fonts/dinish/DINish-Medium.ttf", int(th_ * 2 * .46))
    wide = sum(fnt.getlength(c_) for c_ in tab["text"]); gap_ = (tw * 2 * .80 - wide) / (len(tab["text"]) - 1); x_ = tw * 2 * .10; bb = fnt.getbbox(tab["text"])
    for c_ in tab["text"]:
        dr.text((x_, th_ - (bb[1] + bb[3]) / 2), c_, font=fnt, fill=255); x_ += fnt.getlength(c_) + gap_
    ink = np.asarray(pic.resize((tw, th_), Image.LANCZOS)).astype(float) / 255
    yy, xx = np.mgrid[0:th_, 0:tw]; mm_ = tab["size"][0] * 1000 / tw
    weave = np.sin(2 * np.pi * (xx * mm_ / .42)) * np.sign(np.sin(2 * np.pi * (yy * mm_ / .42))) * .5 + .35 * np.sin(2 * np.pi * (yy * mm_ / .21))
    cl_ = hexc(tab["cloth"]) * (1 + .05 * weave[..., None] + .04 * noise((th_, tw), 1.2, 41)[..., None] + .05 * noise((th_, tw), 40, 42)[..., None])
    ink_ = np.clip(ink * (1 + .25 * weave), 0, 1) * (.94 + .04 * noise((th_, tw), 2, 43)); cl_ = cl_ * (1 - ink_[..., None]) + hexc(tab["ink"]) * ink_[..., None]
    ed_ = np.minimum(np.minimum(xx, tw - 1 - xx), np.minimum(yy, th_ - 1 - yy)) * mm_; cl_ *= (.72 + .28 * smooth(ed_ / .7))[..., None]
    hgt_ = .03 * weave + .10 * smooth(ed_ / .9) - .03 * ink
    for side__ in (.055, .945):                                                  # sewn down at the two short ends
        for k_ in range(int(tab["size"][1] * 1000 / 1.5)):
            cy_ = (k_ + .5) * 1.5 / mm_; d_ = np.hypot((xx - side__ * tw) / (.16 / mm_), np.maximum(np.abs(yy - cy_) - .42 / mm_, 0) / (.16 / mm_)); st_ = smooth(1.35 - d_)
            cl_ = cl_ * (1 - .8 * st_[..., None]) + hexc("#e6e0d2") * .8 * st_[..., None]; hgt_ += .10 * st_ - .07 * smooth(1.9 - d_)
    aot = np.clip(.55 + .45 * smooth(ed_ / 1.2), 0, 1)
    save("tab", srgb(np.clip(cl_, 0, 1)) * 255 + .5, detail_normal(np.zeros((th_, tw, 3)) + np.array([127.5, 127.5, 255]), hgt_, 1 / mm_), orm(aot, np.full((th_, tw), .92)))
Image.fromarray((srgb(np.clip(hl, 0, 1)) * 255 + .5).astype(np.uint8)).save(TEX + "/hat_albedo_tinted.png", compress_level=4)
tint = P["hat"].get("tint")
if tint:
    hl = hl / np.median(hl[hl.sum(-1) > .02], 0) * hexc(tint)
    Image.fromarray((srgb(np.clip(hl, 0, 1)) * 255 + .5).astype(np.uint8)).save(TEX + "/hat_albedo_tinted.png", compress_level=4)
aoh = texel_ao(hv, hn, H["f"], H["uv"], occ, 512, .05)
aoh = cv2.resize(aoh, (s, s), interpolation=cv2.INTER_CUBIC)
nz = np.asarray(Image.open(TEX + "/hat_normal.png").convert("RGB")).astype(float)[..., 2] / 127.5 - 1
cav = np.clip((hl.mean(-1) / np.maximum(ndimage.gaussian_filter(hl.mean(-1), 12), 1e-4)), .55, 1.15)
save("hat", orm=orm(np.clip(.3 + .7 * aoh, 0, 1) * np.clip(cav, .6, 1), np.full((s, s), .93)))
np.savez_compressed(OUT + "/extra.npz", **ex)
print("saved extra.npz;", {k: v.shape for k, v in ex.items() if k.endswith("_f")})
