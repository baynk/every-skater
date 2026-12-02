#!/usr/bin/env python3
"""Choose the skater's track and good prompt frames for SAM2 from the detections.

  autoprompt.py NAME [NAME ...]    writes work/track/seg/NAME/prompts.json and track.jpg (a sheet to check)

A segment may carry seed=(frame, x, y): a point inside the skater, to settle who is who.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cv2
import numpy as np
import segio
from segs import SEGS
from detect import iou


def center(b):
    return np.array([(b[0] + b[2]) / 2, (b[1] + b[3]) / 2])


def stills(name):
    """Photo bursts: the camera moves a lot between photos but keeps the skater large and near the middle."""
    det = {int(k): v for k, v in segio.jload(segio.d(name, "det.json")).items()}
    ns = sorted(det)
    H, W = segio.load_frame(name, ns[0]).shape[:2]
    seeds = {q[0]: q[1:] for q in SEGS[name].get("seed", [])}
    path = {}
    for n in ns:
        q = []
        for x in det[n]:
            if x[0] != "person":
                continue
            b = x[2:]
            h = b[3] - b[1]
            c = center(b)
            boards = [np.linalg.norm(center(k[2:]) - [c[0], b[3]]) / h for k in det[n] if k[0] == "skateboard"]
            v = np.log(h / H) + 0.6 * x[1] - 2.0 * (abs(c[0] - W / 2) / W) ** 2 + (0.5 if min(boards + [9]) < 0.4 else 0)
            if n in seeds:
                v += 20 if b[0] <= seeds[n][0] <= b[2] and b[1] <= seeds[n][1] <= b[3] else -20
            q.append((v, b))
        if q:
            path[n] = max(q)[1]
    return ns, path, det


def track(name):
    if SEGS[name]["cam"] == "still":
        return stills(name)
    det = {int(k): v for k, v in segio.jload(segio.d(name, "det.json")).items()}
    ns = sorted(det)
    seed = SEGS[name].get("seed")
    seeds = {q[0]: q[1:] for q in ([seed] if seed and not isinstance(seed, list) else seed or [])}
    cands = []
    for n in ns:
        P = [x for x in det[n] if x[0] == "person"]
        B = [x for x in det[n] if x[0] == "skateboard"]
        q = []
        for p in P:
            b = p[2:]
            h = b[3] - b[1]
            foot = np.array([(b[0] + b[2]) / 2, b[3]])
            near = min([np.linalg.norm(center(k[2:]) - foot) / h for k in B] + [1.5])
            c = 0.8 * (1 - p[1]) + 1.2 * min(near, 1.5) - 0.0006 * h
            if n in seeds:
                inside = b[0] <= seeds[n][0] <= b[2] and b[1] <= seeds[n][1] <= b[3]
                c += -20 if inside else 20
            q.append((b, c))
        cands.append(q)
    # Viterbi with gaps allowed
    INF = 1e9
    best = []
    prevs = []
    last = None                       # (index into cands, costs)
    for i, q in enumerate(cands):
        if not q:
            best.append(None)
            prevs.append(None)
            continue
        if last is None:
            best.append([c for _, c in q])
            prevs.append([None] * len(q))
        else:
            li = last
            gap = i - li
            C, Pp = [], []
            for b, c in q:
                bc, bp = INF, None
                for j, (pb, _) in enumerate(cands[li]):
                    h = max(pb[3] - pb[1], b[3] - b[1])
                    dist = np.linalg.norm(center(b) - center(pb)) / h / max(1, gap) ** 0.7
                    sz = abs(np.log((b[3] - b[1]) / (pb[3] - pb[1]))) / max(1, gap) ** 0.5
                    v = best[li][j] + 6.0 * max(0, dist - 0.05) + 1.5 * sz
                    if v < bc:
                        bc, bp = v, j
                C.append(bc + c)
                Pp.append((li, bp))
            best.append(C)
            prevs.append(Pp)
        last = i
    path = {}
    if last is None:
        return ns, path, det
    j = int(np.argmin(best[last]))
    i = last
    while i is not None:
        path[ns[i]] = cands[i][j][0]
        p = prevs[i][j]
        if p is None:
            break
        i, j = p
    return ns, path, det


def boards_for(path, det):
    out = {}
    for n, b in path.items():
        h, w = b[3] - b[1], b[2] - b[0]
        bb = []
        for x in det[n]:
            if x[0] != "skateboard":
                continue
            k = x[2:]
            c = center(k)
            if b[0] - 0.5 * h < c[0] < b[2] + 0.5 * h and b[1] + 0.35 * h < c[1] < b[3] + 0.35 * h and (k[2] - k[0]) < 1.3 * h:
                bb.append((x[1] - 0.3 * np.linalg.norm(c - np.array([(b[0] + b[2]) / 2, b[3]])) / h, x[1], k))
        if bb:
            out[n] = max(bb)[1:]
    return out


def run(name):
    ns, path, det = track(name)
    bd = boards_for(path, det)
    pr = []
    # person: up to 3 well-separated confident frames
    if path:
        L = sorted(path)
        conf = {n: next((x[1] for x in det[n] if x[0] == "person" and x[2:] == path[n]), 0.3) for n in L}
        for lo, hi in ((0.0, 0.34), (0.34, 0.67), (0.67, 1.01)):
            seg = L[int(lo * len(L)):int(np.ceil(hi * len(L)))]
            if seg:
                n = max(seg, key=lambda m: conf[m])
                pr.append(dict(frame=n, obj="skater", box=path[n], score=conf[n]))
    if bd:
        L = sorted(bd)
        for lo, hi in ((0.0, 0.34), (0.34, 0.67), (0.67, 1.01)):
            seg = L[int(lo * len(L)):int(np.ceil(hi * len(L)))]
            if seg:
                n = max(seg, key=lambda m: bd[m][0])
                if bd[n][0] > 0.45:
                    pr.append(dict(frame=n, obj="board", box=bd[n][1], score=bd[n][0]))
    segio.jsave(segio.d(name, "track.json"), {str(k): v for k, v in path.items()})
    pj = segio.d(name, "prompts.json")
    old = segio.jload(pj, [])
    manual = [p for p in old if p.get("manual")]
    if not manual:
        segio.jsave(pj, pr)
    # check strip: frames spread through the segment plus the prompt frames, cropped loosely round the action
    tiles = []
    pf = {(p["frame"], p["obj"]): p for p in pr}
    sel = [ns[i] for i in np.linspace(0, len(ns) - 1, 9).astype(int)]
    for n in sorted(set(sel) | {p["frame"] for p in pr})[:14]:
        im = segio.load_frame(name, n)
        if n in path:
            b = [int(v) for v in path[n]]
            cv2.rectangle(im, (b[0], b[1]), (b[2], b[3]), (0, 255, 0), max(2, im.shape[1] // 500))
        if n in bd:
            b = [int(v) for v in bd[n][1]]
            cv2.rectangle(im, (b[0], b[1]), (b[2], b[3]), (0, 0, 255), max(2, im.shape[1] // 500))
        s = 250 / im.shape[1]
        im = cv2.resize(im, (250, int(im.shape[0] * s)), interpolation=cv2.INTER_AREA)
        tag = "".join(o[0] for (f, o) in pf if f == n)
        cv2.putText(im, f"{n} {tag}", (3, 12), 0, 0.42, (0, 255, 255), 1, cv2.LINE_AA)
        tiles.append(im)
    while len(tiles) < 14:
        tiles.append(np.zeros_like(tiles[0]))
    strip = np.vstack([np.hstack(tiles[:7]), np.hstack(tiles[7:])])
    bar = np.zeros((16, strip.shape[1], 3), np.uint8)
    cv2.putText(bar, name, (4, 12), 0, 0.45, (255, 255, 255), 1, cv2.LINE_AA)
    cv2.imwrite(segio.d(name, "track.jpg"), np.vstack([bar, strip]), [cv2.IMWRITE_JPEG_QUALITY, 80])
    print(name, "frames", len(ns), "tracked", len(path), "boards", len(bd), [(p["obj"][0], p["frame"], p["score"]) for p in pr], flush=True)


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(SEGS):
        if os.path.exists(segio.d(nm, "det.json")):
            run(nm)
