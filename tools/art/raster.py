"""Small numba rasterisers: triangles in texel space -> coverage, triangle index and barycentrics at texel centres."""
import numba as nb
import numpy as np


@nb.njit(cache=True)
def cover(uv, h, w):
    """uv (n,3,2) in texels. Returns how many triangles cover each texel centre (strict interior counted once per triangle)."""
    out = np.zeros((h, w), np.int32)
    for k in range(uv.shape[0]):
        x0, y0, x1, y1, x2, y2 = uv[k, 0, 0], uv[k, 0, 1], uv[k, 1, 0], uv[k, 1, 1], uv[k, 2, 0], uv[k, 2, 1]
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-12:
            continue
        i0 = max(0, int(np.floor(min(x0, x1, x2) - 0.5)))
        i1 = min(w - 1, int(np.ceil(max(x0, x1, x2) - 0.5)))
        j0 = max(0, int(np.floor(min(y0, y1, y2) - 0.5)))
        j1 = min(h - 1, int(np.ceil(max(y0, y1, y2) - 0.5)))
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                px, py = i + 0.5, j + 0.5
                a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d
                b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d
                c = 1.0 - a - b
                if a > 1e-6 and b > 1e-6 and c > 1e-6:
                    out[j, i] += 1
    return out


@nb.njit(cache=True)
def paint(uv, h, w, grow):
    """For every texel the triangle that covers its centre; with grow > 0 also texels within `grow` texels of a triangle
    (nearest wins). Returns (index or -1, bary a, bary b, distance); barycentrics are clamped to the triangle."""
    idx = np.full((h, w), -1, np.int32)
    ba = np.zeros((h, w), np.float32)
    bb = np.zeros((h, w), np.float32)
    best = np.full((h, w), 1e9, np.float32)
    for k in range(uv.shape[0]):
        P = uv[k]
        x0, y0, x1, y1, x2, y2 = P[0, 0], P[0, 1], P[1, 0], P[1, 1], P[2, 0], P[2, 1]
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        i0 = max(0, int(np.floor(min(x0, x1, x2) - 0.5 - grow)))
        i1 = min(w - 1, int(np.ceil(max(x0, x1, x2) - 0.5 + grow)))
        j0 = max(0, int(np.floor(min(y0, y1, y2) - 0.5 - grow)))
        j1 = min(h - 1, int(np.ceil(max(y0, y1, y2) - 0.5 + grow)))
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                px, py = i + 0.5, j + 0.5
                a = b = c = -1.0
                if abs(d) > 1e-9:
                    a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d
                    b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d
                    c = 1.0 - a - b
                if a >= -1e-6 and b >= -1e-6 and c >= -1e-6 and abs(d) > 1e-9:
                    dist = 0.0
                else:
                    dist = 1e9
                    ra = rb = 0.0
                    for e in range(3):
                        ax, ay = P[e, 0], P[e, 1]
                        bx, by = P[(e + 1) % 3, 0], P[(e + 1) % 3, 1]
                        ex, ey = bx - ax, by - ay
                        l2 = ex * ex + ey * ey
                        t = 0.0
                        if l2 > 1e-16:
                            t = ((px - ax) * ex + (py - ay) * ey) / l2
                            t = min(1.0, max(0.0, t))
                        qx, qy = ax + t * ex - px, ay + t * ey - py
                        dd = np.sqrt(qx * qx + qy * qy)
                        if dd < dist:
                            dist = dd
                            w0 = w1 = 0.0
                            if e == 0:
                                w0, w1 = 1.0 - t, t
                            elif e == 1:
                                w0, w1 = 0.0, 1.0 - t
                            else:
                                w0, w1 = t, 0.0
                            ra, rb = w0, w1
                    if dist > grow:
                        continue
                    a, b = ra, rb
                if dist < best[j, i]:
                    best[j, i] = dist
                    idx[j, i] = k
                    ba[j, i] = a
                    bb[j, i] = b
    return idx, ba, bb, best


@nb.njit(cache=True)
def fill(img, ok, rounds):
    """Grow filled texels outwards (average of filled 8-neighbours) so bilinear reads near a chart's rim are safe."""
    h, w, n = img.shape
    ok = ok.copy()
    img = img.copy()
    for r in range(rounds):
        new = []
        for j in range(h):
            for i in range(w):
                if ok[j, i]:
                    continue
                s = 0.0
                acc = np.zeros(n)
                for dj in range(-1, 2):
                    for di in range(-1, 2):
                        jj, ii = j + dj, i + di
                        if 0 <= jj < h and 0 <= ii < w and ok[jj, ii]:
                            wt = 1.0 if di == 0 or dj == 0 else 0.5
                            s += wt
                            for c in range(n):
                                acc[c] += wt * img[jj, ii, c]
                if s > 0:
                    for c in range(n):
                        img[j, i, c] = acc[c] / s
                    new.append((j, i))
        if len(new) == 0:
            break
        for j, i in new:
            ok[j, i] = True
    return img, ok


@nb.njit(cache=True)
def zbuffer(p, h, w, z):
    """Nearest depth: p (n,3,3) in texels and depth; z (h,w) holds the nearest so far and is lowered in place."""
    for k in range(p.shape[0]):
        x0, y0, x1, y1, x2, y2 = p[k, 0, 0], p[k, 0, 1], p[k, 1, 0], p[k, 1, 1], p[k, 2, 0], p[k, 2, 1]
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-9:
            continue
        i0 = max(0, int(np.floor(min(x0, x1, x2) - 0.5)))
        i1 = min(w - 1, int(np.ceil(max(x0, x1, x2) - 0.5)))
        j0 = max(0, int(np.floor(min(y0, y1, y2) - 0.5)))
        j1 = min(h - 1, int(np.ceil(max(y0, y1, y2) - 0.5)))
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                px, py = i + 0.5, j + 0.5
                a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d
                b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d
                c = 1.0 - a - b
                if a >= -1e-6 and b >= -1e-6 and c >= -1e-6:
                    q = a * p[k, 0, 2] + b * p[k, 1, 2] + c * p[k, 2, 2]
                    if q < z[j, i]:
                        z[j, i] = q


@nb.njit(cache=True)
def _owns(xa, ya, xb, yb, px, py):
    """Left of the edge a-b, or on it when this direction of the edge owns it: two triangles that share an edge never both count a texel."""
    w = (xb - xa) * (py - ya) - (yb - ya) * (px - xa)
    return w > 0 or (w == 0 and (yb > ya or (yb == ya and xb > xa)))


@nb.njit(cache=True)
def through(p, val, h, w, z, t):
    """Multiply t by val[k] wherever triangle k lies nearer than z (panes of glass in front of the first solid thing)."""
    for k in range(p.shape[0]):
        x0, y0, x1, y1, x2, y2 = p[k, 0, 0], p[k, 0, 1], p[k, 1, 0], p[k, 1, 1], p[k, 2, 0], p[k, 2, 1]
        z0, z1, z2 = p[k, 0, 2], p[k, 1, 2], p[k, 2, 2]
        d = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(d) < 1e-9:
            continue
        if d < 0:
            x1, y1, z1, x2, y2, z2 = x2, y2, z2, x1, y1, z1
            d = -d
        i0 = max(0, int(np.floor(min(x0, x1, x2) - 0.5)))
        i1 = min(w - 1, int(np.ceil(max(x0, x1, x2) - 0.5)))
        j0 = max(0, int(np.floor(min(y0, y1, y2) - 0.5)))
        j1 = min(h - 1, int(np.ceil(max(y0, y1, y2) - 0.5)))
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                px, py = i + 0.5, j + 0.5
                if _owns(x0, y0, x1, y1, px, py) and _owns(x1, y1, x2, y2, px, py) and _owns(x2, y2, x0, y0, px, py):
                    a = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / d
                    b = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / d
                    q = a * z0 + b * z1 + (1.0 - a - b) * z2
                    if q < z[j, i]:
                        t[j, i] *= val[k]
