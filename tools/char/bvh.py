"""Small BVH reader and forward kinematics (numpy)."""
import numpy as np


def load(path):
    t = open(path, errors="ignore").read().split()
    i = 0; names, par, off, chans = [], [], [], []
    stack = []; k = 0
    while t[i] != "MOTION":
        w = t[i]
        if w in ("ROOT", "JOINT"):
            names.append(t[i + 1]); par.append(stack[-1] if stack else -1); off.append(None); chans.append([]); cur = len(names) - 1; i += 2
        elif w == "End":
            names.append(names[cur] + "_end"); par.append(stack[-1]); off.append(None); chans.append([]); cur = len(names) - 1; i += 2
        elif w == "{":
            stack.append(cur); i += 1
        elif w == "}":
            stack.pop(); cur = stack[-1] if stack else 0; i += 1
        elif w == "OFFSET":
            off[cur] = [float(x) for x in t[i + 1:i + 4]]; i += 4
        elif w == "CHANNELS":
            n = int(t[i + 1]); chans[cur] = t[i + 2:i + 2 + n]; i += 2 + n
        else:
            i += 1
    n = int(t[i + 2]); dt = float(t[i + 5]); d = np.array(t[i + 6:], float)
    C = sum(len(c) for c in chans); n = min(n, len(d) // C)
    return dict(names=names, par=np.array(par), off=np.array(off), chans=chans, n=n, dt=dt, data=d[:n * C].reshape(n, C))


def _rot(ax, deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a); o = np.zeros_like(a); l = np.ones_like(a)
    m = {"X": [[l, o, o], [o, c, -s], [o, s, c]], "Y": [[c, o, s], [o, l, o], [-s, o, c]], "Z": [[c, -s, o], [s, c, o], [o, o, l]]}[ax]
    return np.array(m).transpose(2, 0, 1)


def fk(b, step=1):
    """World joint positions (frames, joints, 3) and rotations (frames, joints, 3, 3), in file axes (Y up)."""
    D = b["data"][::step]; F = len(D); J = len(b["names"])
    X = np.zeros((F, J, 3)); R = np.tile(np.eye(3), (F, J, 1, 1)); k = 0
    for j in range(J):
        L = np.tile(np.eye(3), (F, 1, 1)); T = np.tile(b["off"][j], (F, 1))
        pos = np.zeros((F, 3)); hp = False
        for c in b["chans"][j]:
            if c.endswith("position"):
                pos[:, "XYZ".index(c[0])] = D[:, k]; hp = True
            else:
                L = L @ _rot(c[0], D[:, k])
            k += 1
        p = b["par"][j]
        if p < 0:
            X[:, j] = pos if hp else T; R[:, j] = L
        else:
            # joint position channels on non-root joints replace the offset when present and non-zero
            o = np.where(np.abs(pos).sum(1, keepdims=True) > 1e-9, pos, T) if hp else T
            X[:, j] = X[:, p] + np.einsum("fij,fj->fi", R[:, p], o); R[:, j] = R[:, p] @ L
    return X, R
