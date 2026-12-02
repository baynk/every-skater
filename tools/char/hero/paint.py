#!/usr/bin/env python3
"""Stage 5: textures for the cloth parts, painted and baked in pattern space.

  .venv/bin/python -I tools/char/hero/paint.py PRESET [--size 2048]

Reads parts.npz; writes work/hero/<preset>/tex/<part>_{albedo,normal,orm}.png.
Folds come from the simulated fine mesh, so they follow the fabric; seams, stitching, pockets, hems, fading and weave are
drawn in the flat pattern, so they follow the grain. Nothing here is photographed or copied.
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
import cloth as C, patterns as PT, meshutil as M, collide, presets
preset = sys.argv[1]
OUT = collide.init(preset); TEX = OUT + "/tex"; os.makedirs(TEX, exist_ok=True)
SIZE = int(sys.argv[sys.argv.index("--size") + 1]) if "--size" in sys.argv else 2048
D = np.load(OUT + "/parts.npz"); P = presets.PRESETS[preset]
lin = lambda c: np.where(np.asarray(c, float) <= .04045, np.asarray(c, float) / 12.92, ((np.asarray(c, float) + .055) / 1.055) ** 2.4)
srgb = lambda c: np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 0) ** (1 / 2.4) - .055)
hexc = lambda h: lin([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
smooth = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
rng = np.random.default_rng(7)


def noise(shape, scale, seed, stretch=(1, 1)):
    """Tileless smooth noise image, about N(0, 1); scale in pixels (rows, cols stretched)."""
    r = np.random.default_rng(seed)
    n = ndimage.gaussian_filter(r.standard_normal(shape).astype(np.float32), (scale * stretch[0], scale * stretch[1]), mode="wrap")
    return n / n.std()


class Sheet:
    """Everything known per texel of one garment's texture."""

    def __init__(self, part, g):
        self.part, self.g, self.S = part, g, SIZE
        uv, f = D[part + "_bake_uv"], D[part + "_bake_f"]
        self.mpt = float(D[part + "_size"]) / SIZE                      # metres per texel
        # only what moves with the cloth: its own folds, and for the trousers the shirt over them (arms and legs would leave stains)
        occ = [(D[p + "_occ_v"], D[p + "_occ_f"]) for p in (("trousers", "tshirt") if part == "trousers" else ("tshirt",))]
        ao = M.ao(D[part + "_bake_x"], D[part + "_bake_n"], occ, rays=72, maxd=.11 if part == "trousers" else .05, eps=.004)
        Aa = M.adjacency(f, len(ao)); ao = np.maximum(ao, M.smooth_rows(Aa, ao[:, None], 6, .6)[:, 0]); ao = M.smooth_rows(Aa, ao[:, None], 2, .5)[:, 0]      # no single dark specks
        A = np.c_[D[part + "_bake_n"], ao, D[part + "_bake_rel"] * 1000, D[part + "_bake_q"], D[part + "_bake_pid"].astype(float), D[part + "_bake_x"]]
        img, mask = M.raster(uv, f, A, SIZE)
        self.mask = mask; self.img = img
        self.fn, self.ao, self.rel6, self.rel30 = img[..., :3], img[..., 3], img[..., 4], img[..., 5]
        self.q = img[..., 6:8]; self.pid = np.where(mask, np.rint(img[..., 8]).astype(int), -1); self.x = img[..., 9:12]
        self.h = np.zeros((SIZE, SIZE))                                 # height detail in mm

    def panel(self, *names):
        return np.isin(self.pid, [self.g.order.index(n) for n in names])

    def dist(self, panel, edge):
        """Distance (m) in the pattern from each texel of a panel to one of its edges, and arc length along it."""
        m = self.panel(panel); d = np.full(m.shape, 9.0); s = np.zeros(m.shape)
        poly = np.asarray([p for n, p in self.g.panels[panel].edges if n == edge][0], float)
        L = C.length(poly); dense = C.resample(poly, max(50, int(L / .001)))
        dd, i = cKDTree(dense).query(self.q[m], workers=1)
        d[m] = dd; s[m] = i * L / (len(dense) - 1)
        return d, s

    def polyline(self, panel, poly):
        m = self.panel(panel); d = np.full(m.shape, 9.0); s = np.zeros(m.shape)
        L = C.length(poly); dense = C.resample(poly, max(20, int(L / .001)))
        dd, i = cKDTree(dense).query(self.q[m]); d[m] = dd; s[m] = i * L / (len(dense) - 1)
        return d, s

    def creases(self, fn):
        """Small creases of the pattern's crease map, straight into the height detail (mm)."""
        class H:
            pass
        h = H(); h.uv = self.q[self.mask]; h.pid = self.pid[self.mask]; h.order = self.g.order; h.panels = self.g.panels; h.par = self.g.par
        z = fn(h); d = np.full(len(z), 9.0)
        for n in h.order:
            k = h.pid == h.order.index(n)
            o = np.concatenate([C.resample(q, max(20, int(C.length(q) / .002))) for _, q in h.panels[n].edges])
            d[k] = cKDTree(o).query(h.uv[k])[0]
        z = z * smooth((d - .003) / .016)
        out = np.zeros((self.S, self.S)); out[self.mask] = z * 1000
        self.h += out
        return out

    def normal(self, detail=1.0):
        """Tangent-space normal map: folds from the fine mesh against the game mesh, plus the height detail."""
        p = self.part
        lo = D[p + "_lip"] < .5
        T = M.tangents(D[p + "_v"], D[p + "_n"], D[p + "_uv"], D[p + "_f"])
        f = D[p + "_f"]; f = f[lo[f].all(1)]
        a, m = M.raster(D[p + "_uv"], f, np.c_[D[p + "_n"], T], SIZE)
        N, Tt, w = a[..., :3], a[..., 3:6], np.sign(a[..., 6:7]); w[w == 0] = 1
        B = np.cross(N, Tt) * w
        r0, r1, r2 = np.cross(B, N), np.cross(N, Tt), np.cross(Tt, B)
        n = np.stack([(self.fn * r0).sum(-1), (self.fn * r1).sum(-1), (self.fn * r2).sum(-1)], -1)
        det = (Tt * r0).sum(-1, keepdims=True); n = np.where(det < 0, -n, n)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        ok = m & self.mask & (n[..., 2] > .02)
        n[~ok] = (0, 0, 1)
        h = M.dilate(self.h, self.mask, 12)
        gx = ndimage.sobel(h, 1) / 8 / (self.mpt * 1000); gy = -ndimage.sobel(h, 0) / 8 / (self.mpt * 1000)    # v is up
        dn = np.stack([-gx * detail, -gy * detail, np.ones_like(gx)], -1)
        nz = np.maximum(n[..., 2:3], .12)
        o = np.concatenate([n[..., :2] / nz + dn[..., :2], np.ones_like(nz)], -1)
        o /= np.linalg.norm(o, axis=-1, keepdims=True)
        return o

    def save(self, albedo, rough, normal, ao):
        mk = self.mask
        A = M.dilate(np.clip(srgb(albedo), 0, 1), mk); R_ = M.dilate(rough, mk); N = M.dilate(normal, mk); O = M.dilate(ao, mk)
        Image.fromarray((A * 255 + .5).astype(np.uint8)).save(f"{TEX}/{self.part}_albedo.png", compress_level=4)
        Image.fromarray(((N * .5 + .5) * 255 + .5).clip(0, 255).astype(np.uint8)).save(f"{TEX}/{self.part}_normal.png", compress_level=4)
        Image.fromarray((np.stack([O, R_, np.zeros_like(R_)], -1).clip(0, 1) * 255 + .5).astype(np.uint8)).save(f"{TEX}/{self.part}_orm.png", compress_level=4)
        print(self.part, "textures", SIZE, "albedo mean", np.round(albedo[mk].mean(0), 3), "rough", rough[mk].mean().round(3), "ao", ao[mk].mean().round(3), flush=True)


def stitch(d, s, at, width=.0007, period=.0034, gap=.28):
    """Row of stitches at distance `at` from an edge: 0..1."""
    line = np.exp(-((d - at) / width) ** 2)
    return line * np.where((s / period) % 1 < 1 - gap, 1.0, .25)


# ================================================================ trousers
def denim():
    kw, _ = collide.trouser_kw(preset, collide.Collider().at({}))
    g = PT.trousers(**kw).build(.0080); sh = Sheet("trousers", g); cfg = P["denim"]
    px = 1 / (sh.mpt * 1000)                                            # texels per mm
    u, v = sh.q[..., 0], sh.q[..., 1]; S = SIZE; m = sh.mask
    base, fade, deep, thread = (hexc(cfg[k]) for k in ("mid", "light", "dark", "thread"))
    # ---- weave: warp slubs run down the leg
    slub = .6 * noise((S, S), .55 * px, 1, (14, .6)) + .4 * noise((S, S), .5 * px, 2, (4, .7))
    weft = noise((S, S), .5 * px, 3, (.7, 7)); grain = rng.standard_normal((S, S)).astype(np.float32)
    mottle = noise((S, S), 11 * px, 4, (1.4, 1)); cloud = noise((S, S), 38 * px, 5)
    # ---- wear: how faded (0 raw .. 1 white-ish)
    w = np.full((S, S), cfg["wash"])
    front = sh.panel("FL", "FR"); back = ~front & m
    side = np.where(sh.panel("FL", "BR"), 1, -1) * u                    # distance from the centre seam outwards, both sides alike
    p = g.par; knee = p["kv"]
    thigh = np.exp(-((side - (p["gf"] + .01)) / .07) ** 2) * np.exp(-((v + .36) / .20) ** 2)
    kn = np.exp(-((side - (p["gf"] + .005)) / .085) ** 2) * np.exp(-((v - knee - .01) / .085) ** 2)
    shin = np.exp(-((side - p["gf"]) / .06) ** 2) * np.exp(-((v - knee + .20) / .16) ** 2)
    seat = np.exp(-((side - .13) / .09) ** 2) * np.exp(-((v + .20) / .075) ** 2)
    w = w + front * (.20 * thigh + .26 * kn + .10 * shin) + back * (.22 * seat + .07 * np.exp(-((v - knee - .12) / .14) ** 2))
    # ---- folds that have been there long enough to wear in
    r6, r30 = sh.rel6, sh.rel30
    s6 = np.where(m, np.tanh(r6 / 1.2), 0); s30 = np.where(m, np.tanh(r30 / 9.0), 0)
    w = w + .050 * ndimage.gaussian_filter(s6, 1.5 * px) + .060 * ndimage.gaussian_filter(s30, 3 * px)
    # whiskers at the hip and honeycombs behind the knee: soft, broken lines across the cloth
    ang = np.where(front, (v + .17) - (side - .03) * .42, 0)
    wh = np.sin(ang * 2 * np.pi / .027 + 1.3 * noise((S, S), 16 * px, 8)) * np.exp(-((v + .205) / .06) ** 2) * np.exp(-((side - .10) / .10) ** 2) * front
    ang2 = v - knee + .010 * np.sin(side * 55) + .10 * np.abs(side - p["gb"])
    hc = np.sin(ang2 * 2 * np.pi / .031 + 1.6 * noise((S, S), 18 * px, 9)) * np.exp(-((v - knee) / .085) ** 2) * back
    brk = smooth(.5 + .5 * noise((S, S), 14 * px, 10))
    cre = (wh * .9 + hc * .8) * brk
    w = w + .075 * np.maximum(cre, 0) - .03 * np.maximum(-cre, 0)
    sh.h += .5 * cre
    # ---- set-in creases everywhere the leg bends and drags, long and shallow
    k1 = noise((S, S), 9 * px, 12, (.55, 1.8)); k2 = noise((S, S), 20 * px, 13, (.6, 1.6)); legz = smooth((-v - .22) / .15)
    crum = (np.abs(k1) ** .8 * np.sign(k1) * .45 + k2 * .9) * legz * (.5 + .5 * smooth(.5 + .7 * noise((S, S), 55 * px, 14)))
    sh.h += crum * cfg.get("crumple", .18)
    w = w + .010 * np.clip(crum, -2, 2)
    cm = sh.creases(lambda h: PT.trouser_creases(h, 1.0, "small"))
    w = w + .030 * np.clip(cm, -1.5, 2)
    # ---- seams
    st = np.zeros((S, S)); dark = np.zeros((S, S))
    pn = noise((S, S), 3.2 * px, 20); pn2 = noise((S, S), 6 * px, 21)

    def pucker(d, s, reach, amp, wl):
        ph = s * 2 * np.pi / wl + .9 * pn2
        return np.sin(ph) * np.exp(-(d / reach) ** 2) * amp * (1 + .5 * pn)
    for a in ("FL", "FR", "BL", "BR"):
        b = a[0] == "B"
        d, s = sh.dist(a, "outseam")
        bump = np.exp(-((d - .0055) / .0035) ** 2) * .45 - np.exp(-(d / .0011) ** 2) * .8
        pk = pucker(d, s, .011, .38, .0125)
        sh.h += bump + pk; w += .10 * np.exp(-((d - .005) / .004) ** 2) + .07 * np.maximum(pk, 0) / .38
        dark = np.maximum(dark, np.exp(-(d / .0011) ** 2))
        d, s = sh.dist(a, "inseam")
        fell = (smooth((.0105 - d) / .0015) if b else 0) * .85
        pk = pucker(d, s, .013, .45, .0115)
        sh.h += fell + pk - np.exp(-(d / .0010) ** 2) * .5; w += .10 * np.exp(-((d - .006) / .006) ** 2) + .08 * np.maximum(pk, 0) / .45
        if b:
            st = np.maximum(st, np.maximum(stitch(d, s, .0022), stitch(d, s, .0088)))
        dark = np.maximum(dark, .8 * np.exp(-(d / .0010) ** 2))
        d, s = sh.dist(a, "crotch")
        pk = pucker(d, s, .010, .35, .012)
        hi = a in ("FL", "BR")
        sh.h += (smooth((.0105 - d) / .0015) * .7 if hi else 0) + pk - np.exp(-(d / .0010) ** 2) * .6
        if hi:
            st = np.maximum(st, np.maximum(stitch(d, s, .0022), stitch(d, s, .0088)))
        w += .09 * np.exp(-((d - .006) / .006) ** 2); dark = np.maximum(dark, .8 * np.exp(-(d / .0010) ** 2))
        d, s = sh.dist(a, "hem")
        rope = np.sin((s * .86 + d * 1.2) * 2 * np.pi / .0105 + 1.2 * pn) * smooth((.016 - d) / .003)
        sh.h += smooth((.0155 - d) / .0012) * 1.1 + rope * .35
        w += smooth((.016 - d) / .004) * (.05 + .10 * np.maximum(rope, 0)) + .30 * np.exp(-(d / .0022) ** 2)
        st = np.maximum(st, stitch(d, s, .0130)); dark = np.maximum(dark, .5 * np.exp(-((d - .0165) / .0009) ** 2))
        d, s = sh.dist(a, "waist")
        sh.h += smooth((.039 - d) / .0012) * 1.3 + pucker(np.abs(d - .039), s, .006, .3, .011)
        w += -.05 * smooth((.039 - d) / .003) + .16 * np.exp(-(d / .0018) ** 2) + .05 * np.exp(-((d - .0385) / .003) ** 2)
        st = np.maximum(st, np.maximum(stitch(d, s, .0028), stitch(d, s, .0362))); dark = np.maximum(dark, .6 * np.exp(-((d - .0400) / .0009) ** 2))
    # ---- front: slant pockets, fly, double-knee panel
    for a, sg in (("FL", 1), ("FR", -1)):
        pe = [q_ for n_, q_ in g.panels[a].edges if n_ == "outseam"][0]
        top = np.array([sg * (kw["waist"] / 4 - .004 - .068), -.039]); bot = pe[np.argmin(np.abs(pe[:, 1] + .165))]
        mid = (top + bot) / 2 + np.array([-sg * .012, -.012])
        cur = C.bezier(top, mid, bot, n=40)
        d, s = sh.polyline(a, cur); ins = (sg * (u - np.interp(v, cur[::-1, 1], cur[::-1, 0])) > 0) & (v > bot[1]) & (v < -.039) & sh.panel(a)
        sh.h += np.where(ins, -.55, 0) + np.exp(-((d - .001) / .002) ** 2) * .4
        st = np.maximum(st, np.where(~ins, np.maximum(stitch(d, s, .0025), stitch(d, s, .0088)), 0))
        dark = np.maximum(dark, .9 * np.exp(-(d / .0010) ** 2) * (v > bot[1])); w += np.where(~ins, .14 * np.exp(-(d / .004) ** 2), 0)
        # knee panel
        for vv in (cfg["knee_top"], cfg["knee_bot"]):
            up = 1 if vv == cfg["knee_bot"] else -1
            yy = v - (vv + .006 * np.cos((side - p["gf"]) * 14))
            on = sh.panel(a); sd = yy * up
            d = np.where(on, np.abs(yy), 9.0)
            sh.h += np.where(on, smooth(sd / .0008 + .5) * 0, 0) + np.where(on, np.exp(-(d / .0012) ** 2) * -.5 + pucker(d, u, .012, .4, .0125), 0)
            for at in (.0022, .0088):
                st = np.maximum(st, np.where(on & (sd > 0), stitch(d, u * 1.0 + .5, at), 0))
            w += np.where(on, .13 * np.exp(-((sd - .0035) / .005) ** 2), 0); dark = np.maximum(dark, np.where(on, .9 * np.exp(-(d / .0010) ** 2), 0))
        kp = sh.panel(a) & (v < cfg["knee_top"]) & (v > cfg["knee_bot"])
        sh.h += np.where(kp, .8, 0); w += np.where(kp, .03, 0)
    fly = np.r_[C.resample([(.040, -.039), (.040, -.125)], 10)[:-1], C.bezier((.040, -.125), (.040, -.160), (.004, -.172), n=20)]
    d, s = sh.polyline("FL", fly)
    st = np.maximum(st, np.maximum(stitch(d, s, .0002), stitch(d, s, .0062) * (u < .036))); sh.h += np.exp(-(d / .006) ** 2) * .5; w += .07 * np.exp(-(d / .006) ** 2)
    # ---- back: yoke and patch pockets
    for a, sg in (("BR", 1), ("BL", -1)):
        on = sh.panel(a)
        uc = sg * u
        yk = np.where(on, v - (-.085 + .16 * np.clip(uc, 0, .3) - .0), 9)
        d = np.abs(yk)
        sh.h += np.where(on, smooth(yk / .0010) * .5 + np.exp(-(d / .0010) ** 2) * -.5, 0) + np.where(on, pucker(d, u, .010, .35, .0115), 0)
        for at in (.0022, .0088):
            st = np.maximum(st, np.where(on & (yk < 0), stitch(d, u + .5, at), 0))
        w += np.where(on, .10 * np.exp(-((yk + .004) / .005) ** 2), 0); dark = np.maximum(dark, np.where(on, .8 * np.exp(-(d / .0010) ** 2), 0))
        cx, top, hw, ht = .118, -.112, .080, .165
        pts = np.array([(cx - hw, top), (cx - hw * .93, top - ht * .80), (cx, top - ht), (cx + hw * .93, top - ht * .80), (cx + hw, top + .010)]) * [sg, 1]
        ring = np.r_[pts, pts[:1]]
        d, s = sh.polyline(a, ring); ins = np.zeros((S, S), bool); ins[on] = C.inside(pts, sh.q[on])
        sd = np.where(ins, d, -d)
        rise = smooth(sd / .0012 + .5)
        sh.h += np.where(on, rise * 1.0, 0) + np.where(on, pucker(d, s, .008, .3, .011), 0)
        for at in (.0024, .0084):
            st = np.maximum(st, np.where(ins, stitch(d, s, at), 0))
        tband = ins & (v > top - .022 + .065 * (uc - cx) * .0)
        w += np.where(ins, .05, 0) + np.where(on, .17 * np.exp(-((sd - .002) / .003) ** 2), 0); dark = np.maximum(dark, np.where(on, np.exp(-((sd + .0008) / .0012) ** 2), 0))
        sh.h += np.where(tband, .4, 0)
    # belt loops
    for a, uu0 in (("FL", .085), ("FR", -.085), ("BR", .03), ("BL", -.03), ("BR", .20), ("BL", -.20)):
        on = sh.panel(a); dd = np.abs(u - uu0); lp = on & (dd < .0065) & (v > -.047)
        sh.h += np.where(lp, 1.8 * smooth((.0065 - dd) / .0012), 0); w += np.where(on & (v > -.047), .16 * np.exp(-((dd - .0055) / .0012) ** 2), 0)
        st = np.maximum(st, np.where(lp, np.exp(-((dd - .0038) / .0007) ** 2), 0))
    # ---- colour
    sh.h += .055 * slub + .03 * weft + .03 * grain
    w = w + .050 * slub + .030 * weft + .022 * grain + .022 * mottle + .030 * cloud
    w = np.clip(w, 0, 1)[..., None]
    col = deep * (1 - w) ** 1.0 + 0
    t = np.clip(w / .5, 0, 1); t2 = np.clip((w - .5) / .5, 0, 1)
    col = deep * (1 - t) + base * t; col = col * (1 - t2) + fade * t2
    col = col * (1 - .40 * dark[..., None])
    col = col * (1 - .85 * st[..., None]) + thread * (1 + .12 * grain[..., None]) * .85 * st[..., None]
    sh.h += st * .32
    # dirt at the hem and where the board rubs: warm grey, uneven
    dz = smooth((.10 - sh.x[..., 2]) / .09) * smooth(.35 + .6 * noise((S, S), 22 * px, 30)) * cfg.get("dirt", .5)
    col = col * (1 - .45 * dz[..., None]) + hexc("#8a8073") * .45 * dz[..., None]
    # cotton hems show the pale inside on the fold
    ao = np.clip(.25 + .75 * sh.ao, 0, 1)
    cav = np.clip(1 + .05 * np.tanh(r6 / .5), .85, 1.08)
    rough = np.clip(.86 + .05 * w[..., 0] - .04 * st, .7, .97)
    sh.save(col * cav[..., None], rough, sh.normal(), ao)


# ================================================================ T-shirt
def jersey():
    kt, _ = collide.tshirt_kw(preset)
    g = PT.tshirt(**kt).build(.0072); sh = Sheet("tshirt", g); cfg = P["jersey"]
    px = 1 / (sh.mpt * 1000); S = SIZE; m = sh.mask; u, v = sh.q[..., 0], sh.q[..., 1]
    base = hexc(cfg["colour"])
    grain = rng.standard_normal((S, S)).astype(np.float32)
    wale = noise((S, S), .45 * px, 1, (9, .55)); pill = noise((S, S), .8 * px, 2); mott = noise((S, S), 9 * px, 3, (1.6, 1)); cloud = noise((S, S), 45 * px, 4)
    sh.h += .018 * wale + .020 * grain + .04 * np.maximum(pill - 1.6, 0)
    cm = sh.creases(lambda h: PT.tshirt_creases(h, 1.0, "small"))
    # shallow creases left by wearing and folding
    c1 = noise((S, S), 13 * px, 5, (1.0, .9)); c2 = noise((S, S), 26 * px, 6, (1.3, .8)); c3 = noise((S, S), 6.5 * px, 7, (.8, 1.2))
    patch = smooth(.45 + .6 * noise((S, S), 70 * px, 8))
    crum = (c2 * .75 + c1 * .5 * patch + np.abs(c3) ** .9 * np.sign(c3) * .16 * patch) * cfg.get("crumple", .12)
    low = .55 + .45 * smooth((-v - .25) / .3)
    body = sh.panel("F", "B"); slv = sh.panel("SL", "SR")
    sh.h += crum * np.where(body, low, np.where(slv, .7, .15))
    st = np.zeros((S, S)); dark = np.zeros((S, S)); lite = np.zeros((S, S))
    pn = noise((S, S), 3 * px, 20)

    def seam(a, e, reach=.007, amp=.30, wl=.010, fold=0.0, groove=.8):
        nonlocal dark, lite
        d, s = sh.dist(a, e)
        pk = np.sin(s * 2 * np.pi / wl + 1.2 * pn) * np.exp(-(d / reach) ** 2) * amp
        sh.h += pk - np.exp(-(d / .0010) ** 2) * groove + (smooth((fold - d) / .0012) * .5 if fold else 0)
        dark = np.maximum(dark, np.exp(-(d / .0011) ** 2)); lite = np.maximum(lite, np.exp(-((d - .003) / .003) ** 2) * .5)
        return d, s
    for a, e in (("F", "shR"), ("F", "shL"), ("B", "shR"), ("B", "shL")):
        d, s = seam(a, e, fold=.009 if a == "B" else 0)
        if a == "B":
            st = np.maximum(st, stitch(d, s, .0075, .0006, .0028))
    for a, e in (("F", "sideR"), ("F", "sideL"), ("B", "sideR"), ("B", "sideL"), ("SL", "underA"), ("SL", "underB"), ("SR", "underA"), ("SR", "underB")):
        seam(a, e, .006, .22)
    for a, e in (("F", "ahR"), ("F", "ahL"), ("B", "ahR"), ("B", "ahL"), ("SL", "capA"), ("SL", "capB"), ("SR", "capA"), ("SR", "capB")):
        d, s = seam(a, e, .008, .30, .011, fold=.008 if a in "FB" else 0)
        if a in ("F", "B"):
            st = np.maximum(st, stitch(d, s, .0068, .0006, .0028))
    for a in ("F", "B", "SL", "SR"):
        d, s = sh.dist(a, "hem")
        pk = np.sin(s * 2 * np.pi / .012 + 1.4 * pn) * np.exp(-((d - .021) / .006) ** 2) * .28
        sh.h += smooth((.0225 - d) / .0012) * .8 + pk
        st = np.maximum(st, np.maximum(stitch(d, s, .0185, .0006, .0028), stitch(d, s, .0215, .0006, .0028)))
        dark = np.maximum(dark, .5 * np.exp(-((d - .0235) / .0010) ** 2)); lite = np.maximum(lite, .6 * np.exp(-(d / .0018) ** 2))
    for a, e in (("F", "neck"), ("B", "neck")):
        d, s = seam(a, e, .010, .35, .0115)
        st = np.maximum(st, np.maximum(stitch(d, s, .0030, .0006, .0028), stitch(d, s, .0060, .0006, .0028)))
    rib = sh.panel("RF", "RB")
    sh.h += np.where(rib, .55 * np.sin(u * 2 * np.pi / .0030), 0)
    ribc = np.where(rib, .5 + .5 * np.sin(u * 2 * np.pi / .0030), .5)
    # ---- colour
    r6, r30 = sh.rel6, sh.rel30
    k = 1 + .007 * wale + .012 * grain + .016 * mott + .022 * cloud + .012 * np.clip(cm, -2, 2) + .014 * np.tanh(r30 / 9) + .014 * np.tanh(r6 / 1.2) + .05 * lite
    k = k * np.where(rib, .86 + .20 * ribc, 1.0) * (1 - .30 * dark)
    col = base * k[..., None]
    wash = np.clip(cfg.get("fade", .08) * (1 + .25 * np.tanh(r30 / 9) + .35 * cloud), 0, .5)[..., None]
    col = col * (1 - wash) + (base * .45 + .40) * wash
    col = col * (1 - .22 * st[..., None]) + base * 1.22 * .22 * st[..., None]
    sh.h += st * .22
    dz = smooth((-v - kt.get("L", .705) + .20) / .2) * smooth(.2 + .6 * noise((S, S), 24 * px, 31)) * cfg.get("dirt", .15) * body
    col = col * (1 - .3 * dz[..., None]) + hexc("#7d7468") * .3 * dz[..., None]
    ao = np.clip(.38 + .62 * sh.ao, 0, 1)
    rough = np.clip(.88 + .03 * mott, .8, .96)
    sh.save(col, rough, sh.normal(), ao)


if __name__ == "__main__":
    which = [a for a in sys.argv[2:] if a in ("trousers", "tshirt")] or ["trousers", "tshirt"]
    if "trousers" in which:
        denim()
    if "tshirt" in which:
        jersey()
