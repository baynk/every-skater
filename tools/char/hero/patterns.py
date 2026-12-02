"""Garment patterns (metres) and how to hang them round a body before sewing."""
import numpy as np
import cloth as C


def mirror(p):
    return np.asarray(p, float) * [-1, 1]


# ---------------------------------------------------------------- trousers
def trousers(waist=.88, hip=1.10, rise_f=.245, rise_b=.285, inseam=.855, thigh=.735, knee=.585, hem=.515, cf=.055, cb=.12, hipdrop=.17, tilt=.03, lift=.03):
    """Five-panel-free baggy trouser: front and back for each leg. u runs from the centre seam (0) to the outseam, v is down from the waist."""
    wf, wb = waist / 4 - .004, waist / 4 + .004
    hf, hb = hip / 4 - .012, hip / 4 + .012
    tf, tb = thigh * .455, thigh * .545
    kf, kb = knee * .47, knee * .53
    mf, mb = hem * .475, hem * .525
    kv = -(rise_f + inseam * .42); ev = -(rise_f + inseam)
    # front: crotch point at u = -cf
    gf = (-cf + (tf - cf)) / 2               # grain line
    A = (0, 0); Bf = (wf, 0)
    crotch_f = np.r_[C.resample([A, (0, -hipdrop + .02)], 8)[:-1], C.bezier((0, -hipdrop + .02), (0, -rise_f + .004), (-cf, -rise_f), n=16)]
    inseam_f = np.r_[C.bezier((-cf, -rise_f), (-cf + .022, -rise_f - .06), (gf - kf / 2, kv), n=16)[:-1], C.resample([(gf - kf / 2, kv), (gf - mf / 2, ev)], 10)]
    hem_f = [(gf - mf / 2, ev), (gf + mf / 2, ev)]
    out_f = np.r_[C.resample([(gf + mf / 2, ev), (gf + kf / 2, kv)], 10)[:-1], C.bezier((gf + kf / 2, kv), (tf - cf + .004, -rise_f - .02), (hf, -hipdrop), n=14)[:-1], C.bezier((hf, -hipdrop), (hf + .004, -.07), Bf, n=10)]
    waist_f = [Bf, A]
    F = [("crotch", crotch_f), ("inseam", inseam_f), ("hem", hem_f), ("outseam", out_f), ("waist", waist_f)]
    # back: centre seam leans out and rises
    gb = (-cb + (tb - cb)) / 2
    Ab = (tilt, lift); Bb = (tilt + wb, .004)
    evb, kvb, rb = ev, kv, -rise_b
    crotch_b = np.r_[C.resample([Ab, (.006, -hipdrop + .03)], 8)[:-1], C.bezier((.006, -hipdrop + .03), (-.012, rb + .006), (-cb, rb), n=18)]
    inseam_b = np.r_[C.bezier((-cb, rb), (-cb + .05, rb - .07), (gb - kb / 2, kvb), n=16)[:-1], C.resample([(gb - kb / 2, kvb), (gb - mb / 2, evb)], 10)]
    hem_b = [(gb - mb / 2, evb), (gb + mb / 2, evb)]
    out_b = np.r_[C.resample([(gb + mb / 2, evb), (gb + kb / 2, kvb)], 10)[:-1], C.bezier((gb + kb / 2, kvb), (tb - cb + .004, rb - .02), (hb + .012, -hipdrop), n=14)[:-1], C.bezier((hb + .012, -hipdrop), (hb + .014, -.07), Bb, n=10)]
    waist_b = [Bb, Ab]
    Bk = [("crotch", crotch_b), ("inseam", inseam_b), ("hem", hem_b), ("outseam", out_b), ("waist", waist_b)]

    def flip(edges):
        return [(n, mirror(p)) for n, p in edges]
    # pattern x as seen from outside: front-left +u, front-right -u, back-left -u, back-right +u
    panels = [C.Panel("FL", F), C.Panel("FR", flip(F)), C.Panel("BL", flip(Bk)), C.Panel("BR", Bk)]
    seams = [(("FL", "outseam"), ("BL", "outseam"), False), (("FR", "outseam"), ("BR", "outseam"), False),
             (("FL", "inseam"), ("BL", "inseam"), False), (("FR", "inseam"), ("BR", "inseam"), False),
             (("FL", "crotch"), ("FR", "crotch"), False), (("BL", "crotch"), ("BR", "crotch"), False)]
    g = C.Garment(panels, seams)
    g.par = dict(rise_f=rise_f, rise_b=rise_b, inseam=inseam, gf=gf, gb=gb, F=F, B=Bk, hipdrop=hipdrop, kv=kv, ev=ev, waist=waist)
    return g


def _span(edges, v):
    """u range of a panel (left edge = crotch+inseam, right edge = outseam) at height v."""
    d = dict(edges)
    left = np.r_[d["crotch"], d["inseam"][1:]]; right = d["outseam"][::-1]
    lo = np.interp(-v, -left[:, 1], left[:, 0]); hi = np.interp(-v, -right[:, 1], right[:, 0])
    return lo, hi


def gather(p, ztop, zhem=.135, S0=.42):
    """Map of pattern coordinates with the spare leg length squashed out of the bottom S0 metres (k = 0) or all there (k = 1)."""
    vs = p["ev"] + S0; rho = 1 - (zhem - (ztop + p["ev"])) / S0

    def f(q, k):
        r = rho + (1 - rho) * k
        return np.c_[q[:, 0], np.where(q[:, 1] < vs, vs + (q[:, 1] - vs) * r, q[:, 1])]
    return f


def place_trousers(g, J, ztop, pelvis_c=(0.0, 0.005), Rx=.185, Ry=.15, zhem=.135):
    """Wrap each leg as a tube round the leg, blending into an oval round the hips."""
    p = g.par; out = np.zeros((len(g.uv), 3))
    for i, n in enumerate(g.order):
        m = g.pid == i; q = g.uv[m].copy()
        side = 1 if n[1] == "L" else -1; front = n[0] == "F"
        if n in ("FR", "BL"):
            q[:, 0] *= -1
        u, v = q[:, 0], q[:, 1]
        E = p["F"] if front else p["B"]
        lo, hi = _span(E, v)
        z = ztop + gather(p, ztop, zhem)(q, 0.0)[:, 1]
        hip, ank = J["LeftUpperLeg"], J["LeftFoot"]
        t = np.clip((hip[2] - z) / (hip[2] - ank[2]), -.2, 1.15)
        lx = hip[0] + (ank[0] - hip[0]) * t; ly = hip[1] + (ank[1] - hip[1]) * t - .01
        s = (u - lo) / np.maximum(hi - lo, 1e-6)
        th = (s - .5) * np.pi
        fl, fh = _span(p["F"], v); bl, bh = _span(p["B"], v)
        R = np.maximum((fh - fl) + (bh - bl), .3) / (2 * np.pi)
        sy = -1 if front else 1
        leg = np.c_[side * (lx + R * np.sin(th)), ly + sy * R * np.cos(th), z]
        sp = np.clip(u, 0, None) / np.maximum(hi, 1e-6); tp = sp * np.pi / 2
        pel = np.c_[side * (pelvis_c[0] + Rx * np.sin(tp)), pelvis_c[1] + sy * Ry * np.cos(tp), z]
        b = np.clip((v + p["rise_f"] + .02) / .13, 0, 1); b = b * b * (3 - 2 * b)
        out[m] = pel * b[:, None] + leg * (1 - b[:, None])
    return out


# ---------------------------------------------------------------- T-shirt
def tshirt(W=.615, L=.705, sw=.55, nw=.196, ndf=.098, ndb=.026, slope=.045, ah=.262, sl=.235, ow=.205, cap=.062, hemw=.61, rib=.024, ribk=.90):
    def body(nd):
        neck = np.r_[C.bezier((nw / 2, 0), (nw / 2 - .006, -nd * .95), (0, -nd), n=18)[:-1], C.bezier((0, -nd), (-nw / 2 + .006, -nd * .95), (-nw / 2, 0), n=18)]
        shL = [(-nw / 2, 0), (-sw / 2, -slope)]; ahL = C.bezier((-sw / 2, -slope), (-sw / 2 + .022, -ah * .72), (-W / 2, -ah), n=16)
        sideL = [(-W / 2, -ah), (-hemw / 2, -L)]
        hem = C.bezier((-hemw / 2, -L), (0, -L - .006), (hemw / 2, -L), n=20)
        sideR = [(hemw / 2, -L), (W / 2, -ah)]; ahR = C.bezier((W / 2, -ah), (sw / 2 - .022, -ah * .72), (sw / 2, -slope), n=16)
        shR = [(sw / 2, -slope), (nw / 2, 0)]
        return [("neck", neck), ("shL", shL), ("ahL", ahL), ("sideL", sideL), ("hem", hem), ("sideR", sideR), ("ahR", ahR), ("shR", shR)]
    F, B = body(ndf), body(ndb)
    arm = C.length(dict(F)["ahL"])
    # find the half-width whose cap curve matches the armhole
    lo, hi = .1, .4
    for _ in range(40):
        bw = (lo + hi) / 2
        half = C.bezier((-bw, 0), (-bw * .55, 0.0), (-bw * .42, cap), (0, cap), n=30)
        lo, hi = (bw, hi) if C.length(half) < arm else (lo, bw)
    half2 = C.bezier((0, cap), (bw * .42, cap), (bw * .55, 0.0), (bw, 0), n=30)
    ln = sl
    S = [("capA", half[::-1]), ("underA", [(-bw, 0), (-ow, -(ln - cap))]), ("hem", [(-ow, -(ln - cap)), (ow, -(ln - cap))]), ("underB", [(ow, -(ln - cap)), (bw, 0)]), ("capB", half2[::-1])]
    # S is CCW: start at cap top, go left down the cap, down, along hem, up, back up the cap
    nf, nbk = C.length(dict(F)["neck"]), C.length(dict(B)["neck"])

    def strip(l):
        return [("bottom", [(-l / 2, 0), (l / 2, 0)]), ("eR", [(l / 2, 0), (l / 2, rib)]), ("top", [(l / 2, rib), (-l / 2, rib)]), ("eL", [(-l / 2, rib), (-l / 2, 0)])]
    panels = [C.Panel("F", F), C.Panel("B", B), C.Panel("SL", S), C.Panel("SR", S), C.Panel("RF", strip(nf * ribk)), C.Panel("RB", strip(nbk * ribk))]
    # Pattern x seen from outside. Front: +x is the wearer's left. Back: +x is the wearer's right.
    seams = [(("F", "shR"), ("B", "shL"), True), (("F", "shL"), ("B", "shR"), True),
             (("F", "sideR"), ("B", "sideL"), True), (("F", "sideL"), ("B", "sideR"), True),
             # left sleeve (pattern +x is to the back): capA = front half, capB = back half
             (("SL", "capA"), ("F", "ahR"), True), (("SL", "capB"), ("B", "ahL"), True), (("SL", "underA"), ("SL", "underB"), True),
             # right sleeve (pattern +x is to the front)
             (("SR", "capB"), ("F", "ahL"), True), (("SR", "capA"), ("B", "ahR"), True), (("SR", "underA"), ("SR", "underB"), True),
             (("RF", "bottom"), ("F", "neck"), True), (("RB", "bottom"), ("B", "neck"), True),
             (("RF", "eR"), ("RB", "eL"), True), (("RF", "eL"), ("RB", "eR"), True)]
    g = C.Garment(panels, seams)
    g.par = dict(W=W, L=L, sw=sw, nw=nw, bw=bw, cap=cap, F=F, B=B, rib=rib, ah=ah)
    return g


def place_tshirt(g, J, z0, yc=.0, depth=.20, rs=.085):
    out = np.zeros((len(g.uv), 3)); p = g.par
    for i, n in enumerate(g.order):
        m = g.pid == i; q = g.uv[m]; x, v = q[:, 0], q[:, 1]
        if n in ("F", "B"):
            X = x if n == "F" else -x
            s = -1 if n == "F" else 1
            out[m] = np.c_[X, yc + s * (depth - (depth - .075) * np.clip(np.abs(X) / .30, 0, 1) ** 2), z0 + v]
        elif n in ("SL", "SR"):
            sd = 1 if n == "SL" else -1
            a, b = J["LeftUpperArm"], J["LeftLowerArm"]
            ax = (b - a) / np.linalg.norm(b - a)
            up = np.array([0, 0, 1.0]); up = up - ax * (up @ ax); up /= np.linalg.norm(up)      # outer/top side of the arm
            fr = np.cross(ax, up)                                   # points to the back for the left arm (checked below)
            if fr[1] < 0:
                fr = -fr
            th = x / p["bw"] * np.pi * .97                          # +x is back on the left sleeve, front on the right
            d = .075 + (p["cap"] - v)                               # distance along the arm from the shoulder joint
            back = np.sin(th) * rs; top = np.cos(th) * rs
            if n == "SR":
                back = -back
            P = a + np.outer(d - .06, ax) + np.outer(top, up) + np.outer(back, fr)
            P[:, 0] *= sd
            out[m] = P
        else:
            par = g.panels["F" if n == "RF" else "B"]; neck = dict(par.edges)["neck"]; ln = C.length(dict(g.panels[n].edges)["bottom"])
            t = (x + ln / 2) / ln
            # strip +x runs opposite to the neck polyline (which goes from +x to -x)
            c = C.resample(neck, 200); k = np.clip((1 - t) * 200, 0, 200); cx = np.interp(k, np.arange(201), c[:, 0]); cv = np.interp(k, np.arange(201), c[:, 1])
            X = cx if n == "RF" else -cx
            s = -1 if n == "RF" else 1
            out[m] = np.c_[X * .95, yc + s * (depth - (depth - .075) * np.clip(np.abs(X) / .30, 0, 1) ** 2), z0 + cv + v]
    return out


# ---------------------------------------------------------------- where each garment has spare cloth, and where it creases
_sm = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))


def tshirt_folds(k=1.0, W=.615, ah=.262, L=.705):
    """Spare cloth for the simulation (big folds)."""
    fb = ("F", "B"); sl = ("SL", "SR")
    arm = lambda q: np.exp(-((np.hypot(np.abs(q[:, 0]) - W / 2 + .02, q[:, 1] + ah + .01)) / .17) ** 2)
    def diag(q, n):                                          # lines run from the armpit in and down
        return np.degrees(np.arctan2(-.30, -np.sign(q[:, 0]) * .24))
    return C.growth([
        (fb, 90, .075 * k, (.34, .060), 101, lambda q, n: _sm((-q[:, 1] - .22) / .22) * (.45 + .55 * _sm((np.abs(q[:, 0]) - .06) / .16))),
        (fb, diag, .080 * k, (.16, .040), 303, lambda q, n: arm(q)),
        (sl, 0, .060 * k, (.12, .036), 404, lambda q, n: _sm((-q[:, 1] + .02) / .06)),
    ])


def trouser_folds(k=1.0):
    fr, bk = ("FL", "FR"), ("BL", "BR")
    sgn = lambda n: 1 if n in ("FL", "BR") else -1
    band = lambda c, w: (lambda q, n: np.exp(-((q[:, 1] - c) / w) ** 2))
    tilt = lambda d: (lambda q, n: np.full(len(q), sgn(n) * float(d)))
    return C.growth([
        (fr, tilt(24), .060 * k, (.16, .034), 11, band(-.215, .075)), (bk, tilt(-22), .060 * k, (.18, .042), 13, band(-.355, .075)),
        (bk, tilt(8), .070 * k, (.16, .038), 14, band(-.60, .12)), (fr + bk, 90, .050 * k, (.40, .058), 15, lambda q, n: _sm((-q[:, 1] - .28) / .12) * _sm((q[:, 1] + .98) / .14)),
        (fr + bk, tilt(10), .045 * k, (.14, .040), 16, lambda q, n: _sm((-q[:, 1] - .78) / .1)),
    ])


def ridges(a, b, seed, sharp=2.0):
    """Crease field in about [-.4, .6]: long crests along a, spaced along b (both already divided by feature size)."""
    p = np.c_[a, b]; w = np.c_[C.noise2(p * .7, 1.0, seed + 1), C.noise2(p * .7 + 9.3, 1.0, seed + 2)] * .35
    c, s = np.cos(.35), np.sin(.35)
    n = C.noise2(p + w, 1.0, seed) + .45 * C.noise2((p + w) @ np.array([[c, -s], [s, c]]) * 1.9, 1.0, seed + 3)
    return (1 - np.minimum(np.abs(n), 1)) ** sharp - .42


def crease_map(g, fields, size="all"):
    """size: "big" (wider than 3 cm, real geometry), "small" (normal map only) or "all".  Height (m) at every pattern vertex.
    Fields: ("line", panels, angle in degrees or f(q, n) -> (along, across), amp, (along, across) sizes, seed, mask) or
    ("star", panels, centre f(panel), amp, (radial, degrees), seed, reach)."""
    h = np.zeros(len(g.uv))
    for kind, names, geo, amp, (s1, s2), seed, mk in fields:
        big = kind == "star" or s2 > .03
        if (size == "big" and not big) or (size == "small" and big):
            continue
        for n in names:
            if n not in g.order:
                continue
            i = g.order.index(n); m = g.pid == i; q = g.uv[m]
            if kind == "line":
                r = geo(q, n) if callable(geo) else geo
                if isinstance(r, tuple):
                    al, ac = r
                else:                                        # one direction for the whole field, so the crests do not swirl
                    th = np.radians(float(r)); al = q[:, 0] * np.cos(th) + q[:, 1] * np.sin(th); ac = -q[:, 0] * np.sin(th) + q[:, 1] * np.cos(th)
                h[m] += amp * mk(q, n) * ridges(al / s1, ac / s2, seed + 41 * i)
            else:
                for c in geo(n):
                    d = q - np.array(c); r = np.hypot(d[:, 0], d[:, 1]); a = np.degrees(np.arctan2(d[:, 1], d[:, 0]))
                    h[m] += amp * ridges(r / s1, a / s2, seed + 41 * i + int(1000 * abs(c[0]))) * np.exp(-(r / mk) ** 2) * _sm((r - .012) / .035)
    return h


_patch = lambda sd, sc=.14, lo=.12: (lambda q, n: lo + (1 - lo) * _sm(.42 + .95 * C.noise2(q, sc, sd + sum(map(ord, n)))))
_mul = lambda *fs: (lambda q, n: np.prod([f(q, n) for f in fs], axis=0))


def tshirt_creases(g, k=1.0, size="all"):
    W, ah, L = g.par["W"], g.par["ah"], .705; fb = ("F", "B"); sl = ("SL", "SR"); bw = g.par["bw"]
    low = lambda q, n: _sm((-q[:, 1] - .13) / .16)
    swag = lambda q, n: (q[:, 0], q[:, 1] - 1.25 * q[:, 0] ** 2)          # shallow U across the belly and lower back
    F = [
        ("star", fb, lambda n: [(W / 2 - .012, -ah), (-W / 2 + .012, -ah)], .0055 * k, (.22, 14.0), 101, .20),
        ("star", sl, lambda n: [(bw, 0), (-bw, 0)], .0042 * k, (.16, 18.0), 111, .13),
        ("line", fb, swag, .0060 * k, (.17, .052), 201, _mul(_patch(202, .17), lambda q, n: _sm((-q[:, 1] - .26) / .14))),
        ("line", fb, 84, .0046 * k, (.24, .048), 301, _mul(_patch(302, .16), lambda q, n: _sm((-q[:, 1] - .22) / .2) * _sm((np.abs(q[:, 0]) - .03) / .12))),
        ("line", sl, 8, .0044 * k, (.12, .036), 401, _mul(_patch(402, .10), lambda q, n: _sm((.05 - q[:, 1]) / .06))),
    ]
    for j, (an, sd) in enumerate(((-32, 11), (24, 12), (75, 13), (-70, 14))):
        F += [("line", fb, an, .0016 * k, (.085, .025), 500 + sd, _mul(_patch(520 + sd, .12, 0), low)), ("line", sl, an, .0013 * k, (.065, .022), 600 + sd, _patch(620 + sd, .09, 0)),
              ("line", fb, an + 13, .0005 * k, (.036, .012), 700 + sd, _mul(_patch(720 + sd, .09, 0), low))]
    return crease_map(g, F, size)


def trouser_creases(g, k=1.0, size="all"):
    fr, bk = ("FL", "FR"), ("BL", "BR"); al = fr + bk
    sgn = lambda n: 1 if n in ("FL", "BR") else -1
    p = g.par; cr = lambda n: [(sgn(n) * (-.055 if n in fr else -.12), -(p["rise_f"] if n in fr else p["rise_b"]))]
    tilt = lambda d: (lambda q, n: sgn(n) * float(d))
    band = lambda c, w: (lambda q, n: np.exp(-((q[:, 1] - c) / w) ** 2))
    kv = p["kv"]; below = lambda a, w: (lambda q, n: _sm((a - q[:, 1]) / w))
    F = [
        ("star", al, cr, .0046 * k, (.22, 13.0), 101, .24),
        ("line", fr, tilt(20), .0036 * k, (.15, .036), 151, _mul(_patch(152), band(-.20, .075))),
        ("line", bk, tilt(6), .0054 * k, (.15, .038), 201, _mul(_patch(202, .12), band(kv, .13))),
        ("line", bk, tilt(-20), .0044 * k, (.17, .042), 251, _mul(_patch(252, .12), band(-.36, .08))),
        ("line", fr, tilt(-12), .0038 * k, (.19, .052), 301, _mul(_patch(302, .18), lambda q, n: _sm((-q[:, 1] - .30) / .1) * _sm((q[:, 1] + .9) / .12))),
        ("line", al, 86, .0036 * k, (.30, .052), 401, _mul(_patch(402, .20), below(-.28, .15))),
        ("line", al, tilt(8), .0046 * k, (.13, .038), 501, _mul(_patch(502, .12), below(-.74, .12))),
    ]
    for an, sd in ((-24, 11), (16, 12), (48, 13)):
        F += [("line", al, tilt(an), .0013 * k, (.085, .024), 600 + sd, _mul(_patch(620 + sd, .13, 0), below(-.08, .08))), ("line", al, tilt(an + 9), .0005 * k, (.036, .012), 700 + sd, _mul(_patch(720 + sd, .10, 0), below(-.06, .06)))]
    F += [("line", bk, tilt(4), .0016 * k, (.10, .022), 801, _mul(_patch(802, .10, 0), band(kv, .11))), ("line", fr, tilt(22), .0013 * k, (.10, .021), 811, _mul(_patch(812, .10, 0), band(-.19, .06)))]
    return crease_map(g, F, size)
