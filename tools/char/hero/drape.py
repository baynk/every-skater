#!/usr/bin/env python3
"""Stage 2: sew and drape the clothes on the body.

  .venv/bin/python -I tools/char/hero/drape.py PRESET trousers|tshirt [--quick]

Writes work/hero/<preset>/<garment>_*.npz (fine drape in the bind pose, plus pose drapes).
"""
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
import cloth as C
import patterns as PT
import rigmath as R
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
preset, what = sys.argv[1:3]
quick = "--quick" in sys.argv
OUT = os.path.join(ROOT, "work/hero", preset)
import collide
from collide import SOLE, Collider, hip_proxy
collide.init(preset)

DENIM = dict(rho=.42, k=2500, b=1.7e-5, thick=.0055, seam=2.5)
JERSEY = dict(rho=.20, k=350, b=2.2e-6, thick=.0045, seam=1.8)


def run(sim, frames, pose_fn, label, **kw):
    t0 = time.time(); prev = pose_fn(0)
    for f in range(frames):
        cur = pose_fn((f + 1) / frames)
        k = {a: (b(f / max(1, frames - 1)) if callable(b) else b) for a, b in kw.items()}
        np_ = sim.frame(prev[0], cur[0], cur[1], **k)
        prev = cur
        if os.environ.get("DBG") and f == frames - 1:
            from scipy.spatial import cKDTree
            sp = np.linalg.norm(sim.v, axis=1); bad = np.where(sp > 1.5)[0]
            d, nr = cKDTree(cur[0]).query(sim.x)
            sd = ((sim.x - cur[0][nr]) * cur[1][nr]).sum(1)
            print("   DBG fast", len(bad), "of", len(sp), "signed dist of fast", np.percentile(sd[bad], [0, 10, 50, 90, 100]).round(4) if len(bad) else "")
            for b in bad[np.argsort(-sp[bad])][:8]:
                print("     ", sim.x[b].round(3), "v", sim.v[b].round(2), "sd", sd[b].round(4), "n", cur[1][nr[b]].round(2), "dist", d[b].round(4))
        if f % 30 == 29 or f == frames - 1:
            print(f"  {label} {f+1}/{frames} pairs {np_} strain {sim.strain()} z {sim.x[:,2].min():.3f}..{sim.x[:,2].max():.3f} vmax {np.abs(sim.v).max():.2f} at {sim.x[np.abs(sim.v).max(1).argmax()].round(2)} {time.time()-t0:.0f}s", flush=True)


def save(name, g, sim, **extra):
    np.savez_compressed(f"{OUT}/{name}.npz", v=sim.x, f=sim.tri, px=sim.panel_x(), uv=g.uv, tri=g.tri, pid=g.pid, weld=g.weld, order=np.array(g.order), h=g.h, **extra)
    print("saved", name, len(sim.x), "verts", len(sim.tri), "tris", flush=True)


col = Collider()
A = col.at({})
bind = R.BIND
broot = (0, 0, R.ground_root(col.J, bind))
static = lambda c: (lambda t: c)

if what == "trousers":
    hc, hf = (.018, .0080) if not quick else (.022, .014)
    kw, ztop = collide.trouser_kw(preset, A)
    g = PT.trousers(**kw).build(hc)
    x = PT.place_trousers(g, col.J, ztop)
    stiffd = lambda gg: np.where(gg.uv[:, 1] > -.042, 25.0, 1.0) * np.where(gg.edge_dist([(n, "hem") for n in gg.order]) < .022, 2.5, 1.0)

    def belt(gg, xx, welded, dz=0.0):
        """Soft pins that hold the waistband on the hips at its designed height (a belt)."""
        ids = np.concatenate([gg.edge_verts(n, "waist") for n in gg.order])
        B = A[0]; tg = []
        for i in ids:
            front = gg.order[gg.pid[i]][0] == "F"
            z = ztop + gg.uv[i, 1] - (.022 if front else 0.0)
            c = np.array([0.0, col.J["Hips"][1] + .005]); d = xx[i, :2] - c; ang = np.arctan2(d[1], d[0])
            q = B[np.abs(B[:, 2] - z) < .014]; q = q[np.abs(q[:, 0]) < .22]
            da = np.abs((np.arctan2(q[:, 1] - c[1], q[:, 0] - c[0]) - ang + np.pi) % (2 * np.pi) - np.pi)
            r = np.linalg.norm(q[:, :2] - c, axis=1)[da < .12].max() + .006
            tg.append([c[0] + r * np.cos(ang), c[1] + r * np.sin(ang), z + dz])
        tg = np.array(tg)
        if welded:
            ids = gg.weld[ids]
        # the back holds the trousers up, the front may ride
        ap = np.where(tg[:, 1] > c[1], 4e-3, 1e-2)
        return ids.astype(np.int64), tg, ap
    rum = lambda gg: C.rumple(gg, .025, .085, 3, fade=[(n, "waist") for n in gg.order])
    s = C.Sim(g, x, DENIM, welded=False, stiff=stiffd(g))
    s.P, s.PT, s.aP = belt(g, x, False)
    d0 = np.linalg.norm(x[g.sew[:, 0]] - x[g.sew[:, 1]], axis=1)
    gm = PT.gather(g.par, ztop)
    s.rest(lambda q: gm(q, 0.0))
    run(s, 50, static(A), "sew", nsub=16, gravity=0.0, sew_rest=lambda t: d0 * max(0.0, 1 - t / .8), drag=8, selfcol=False, mu=.1, gz=.004)
    folds = PT.trouser_folds(float(os.environ.get("FOLDS", 1)))
    s2 = C.Sim(g, s.panel_x(), DENIM, welded=True, stiff=stiffd(g), shrink=rum(g), grow=folds)
    s2.P, s2.PT, s2.aP = belt(g, s.panel_x(), True); s = s2

    def grow(t):
        s.rest(lambda q: gm(q, min(1.0, t * 1.02)))
        return A
    run(s, 110, grow, "grow", nsub=20, drag=4, selfcol=True, mu=.45, gz=.004)
    run(s, 40, static(A), "coarse A", nsub=20, drag=4, selfcol=True, mu=.5, gz=.004)
    save("trousers_A", g, s)
    ez = lambda t: t * t * (3 - 2 * t)
    pt = s.PT.copy()

    def move(p0, r0, p1, r1):
        """Body moving from pose p0 to p1; the belt goes with the hips."""
        def f(t):
            k = ez(t); mid = {b: R.slerp(p1.get(b, np.eye(3)) @ p0.get(b, np.eye(3)).T, k) @ p0.get(b, np.eye(3)) for b in {**p0, **p1}}
            rt = np.array([0, 0, R.ground_root(col.J, mid)]) + np.array([0, 1, 0]) * (r0[1] + (r1[1] - r0[1]) * k)
            Rh = mid.get("Hips", np.eye(3)); H = col.J["Hips"]
            s.PT = (pt - H) @ Rh.T + H + rt
            return col.at(mid, 1, rt)
        return f
    run(s, 60, move({}, (0, 0, 0), bind, broot), "to bind", nsub=20, drag=2, mu=.5, gz=.004)
    croot = np.array([0, 0.0, R.ground_root(col.J, R.CROUCH)])
    run(s, 90, move(bind, broot, R.CROUCH, croot), "to crouch", nsub=20, drag=2, mu=.5, gz=.004)
    run(s, 40, static(col.at(R.CROUCH, 1, croot)), "crouch", nsub=20, drag=3, mu=.5, gz=.004)
    save("trousers_crouch", g, s)
    run(s, 80, move(R.CROUCH, croot, bind, broot), "back to bind", nsub=20, drag=2, mu=.5, gz=.004, selfk=.5)
    Bb = col.at(bind, 1, broot)
    run(s, 50, static(Bb), "coarse bind", nsub=20, drag=3, mu=.5, gz=.004)
    save("trousers_bindc", g, s)
    g2 = PT.trousers(**kw).build(hf)
    px = C.transfer(g, s.panel_x(), g2)
    s = C.Sim(g2, px, DENIM, welded=True, stiff=stiffd(g2), shrink=rum(g2), grow=folds)
    s.P, s.PT, s.aP = belt(g2, px, True, dz=broot[2])
    run(s, 110 if not quick else 60, static(Bb), "fine bind", nsub=30, drag=lambda t: 1.5 + 9 * t, mu=.5, gz=.004)
    save("trousers_bind", g2, s)

if what == "tshirt":
    hc, hf = (.016, .0072) if not quick else (.02, .013)
    kw, z0 = collide.tshirt_kw(preset)
    g = PT.tshirt(**kw).build(hc)
    G = R.fk(col.J, bind, 1, broot); Jb = {k: G[k][1] for k in G}
    Bb = col.at(bind, 1, broot)
    tr = np.load(OUT + "/trousers_bind.npz")
    hp = hip_proxy(col, bind, broot, tr["v"])
    both = (np.r_[Bb[0], hp[0]], np.r_[Bb[1], hp[1]]); depth = np.r_[np.full(len(Bb[0]), .12), np.full(len(hp[0]), .06)]
    x = PT.place_tshirt(g, Jb, z0 + broot[2] - .01, yc=Jb["UpperChest"][1] - .015)
    hems = lambda gg: [("F", "hem"), ("B", "hem"), ("SL", "hem"), ("SR", "hem")]
    stiffs = lambda gg: np.where(gg.edge_dist(hems(gg)) < .022, 3.0, 1.0) * np.where(gg.pid >= 4, 2.5, 1.0)
    s = C.Sim(g, x, JERSEY, welded=False, stiff=stiffs(g))
    d0 = np.linalg.norm(x[g.sew[:, 0]] - x[g.sew[:, 1]], axis=1)
    run(s, 70, static(both), "sew", nsub=16, gravity=0.0, sew_rest=lambda t: d0 * max(0.0, 1 - t / .8), drag=6, selfcol=False, mu=.1, depth=depth)
    rum = lambda gg: C.rumple(gg, .022, .075, 11, fade=[("RF", "top"), ("RB", "top"), ("RF", "bottom"), ("RB", "bottom")])
    folds = PT.tshirt_folds(float(os.environ.get("FOLDS", 1)))
    s = C.Sim(g, s.panel_x(), JERSEY, welded=True, stiff=stiffs(g), shrink=rum(g), grow=folds)
    run(s, 50, static(both), "coarse", nsub=20, drag=3, mu=.35, depth=depth)
    ez = lambda t: t * t * (3 - 2 * t)
    PADM = .012

    def move(p0, p1):
        def f(t):
            mid = R.blend(p0, p1, ez(t)); rt = np.array([0, 0, R.ground_root(col.J, mid)])
            return col.at(mid, 1, rt, pad=PADM)
        return f
    def excursion(nm, ps, mu):
        rt = np.array([0, 0, R.ground_root(col.J, ps)])
        run(s, 90, move(bind, ps), "to " + nm, nsub=20, drag=2, mu=mu)
        run(s, 60, static(col.at(ps, 1, rt, pad=PADM)), nm, nsub=20, drag=3, mu=mu)
        save("tshirt_" + nm, g, s)
        return rt
    excursion("armsup", R.ARMSUP, .35)
    run(s, 80, move(R.ARMSUP, bind), "back from armsup", nsub=20, drag=2, mu=.3)
    run(s, 60, static(both), "coarse bind", nsub=20, drag=3, mu=.35, depth=depth)
    save("tshirt_bindc", g, s)
    keep = (s.x.copy(), s.v.copy())
    g2 = PT.tshirt(**kw).build(hf)
    sc, s = s, C.Sim(g2, C.transfer(g, s.panel_x(), g2), JERSEY, welded=True, stiff=stiffs(g2), shrink=rum(g2), grow=folds)
    run(s, 110 if not quick else 60, static(both), "fine", nsub=32, drag=lambda t: 2 + 7 * t, mu=.35, depth=depth)
    save("tshirt_bind", g2, s)
    s = sc
    excursion("crouch", R.CROUCH, .08)
