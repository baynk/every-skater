"""Inference-only DSTformer (MotionBERT, Apache-2.0, github.com/Walter0807/MotionBERT) and helpers.

Rewritten from the published architecture so that no downloaded code is executed; the weights are
loaded with weights_only=True.
"""
import os
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W = os.path.join(ROOT, "work", "models", "motionbert")
CFG = {"ft_h36m": dict(dim=512, mlp=1024), "global_lite": dict(dim=256, mlp=1024)}
H36M = ["hip", "rhip", "rknee", "rankle", "lhip", "lknee", "lankle", "spine", "neck", "nose", "head",
        "lshoulder", "lelbow", "lwrist", "rshoulder", "relbow", "rwrist"]
H36M_FLIP = [0, 4, 5, 6, 1, 2, 3, 7, 8, 9, 10, 14, 15, 16, 11, 12, 13]


class Attn(nn.Module):
    def __init__(self, dim, heads, temporal):
        super().__init__()
        self.h, self.temporal = heads, temporal
        self.qkv = nn.Linear(dim, dim * 3)
        self.proj = nn.Linear(dim, dim)

    def forward(self, x, T):
        B, N, C = x.shape                                # B = batch*T, N joints
        q, k, v = self.qkv(x).reshape(B, N, 3, self.h, C // self.h).permute(2, 0, 3, 1, 4)
        if self.temporal:
            def r(a):
                return a.reshape(-1, T, self.h, N, C // self.h).permute(0, 2, 3, 1, 4)   # b,h,N,T,c
            o = F.scaled_dot_product_attention(r(q), r(k), r(v))
            o = o.permute(0, 3, 2, 1, 4).reshape(B, N, C)
        else:
            o = F.scaled_dot_product_attention(q, k, v).transpose(1, 2).reshape(B, N, C)
        return self.proj(o)


class Mlp(nn.Module):
    def __init__(self, dim, hid):
        super().__init__()
        self.fc1, self.fc2 = nn.Linear(dim, hid), nn.Linear(hid, dim)

    def forward(self, x):
        return self.fc2(F.gelu(self.fc1(x)))


class Block(nn.Module):
    def __init__(self, dim, heads, hid, order):
        super().__init__()
        self.norm1_s, self.norm1_t = nn.LayerNorm(dim, eps=1e-6), nn.LayerNorm(dim, eps=1e-6)
        self.norm2_s, self.norm2_t = nn.LayerNorm(dim, eps=1e-6), nn.LayerNorm(dim, eps=1e-6)
        self.attn_s, self.attn_t = Attn(dim, heads, False), Attn(dim, heads, True)
        self.mlp_s, self.mlp_t = Mlp(dim, hid), Mlp(dim, hid)
        self.order = order

    def s(self, x, T):
        x = x + self.attn_s(self.norm1_s(x), T)
        return x + self.mlp_s(self.norm2_s(x))

    def t(self, x, T):
        x = x + self.attn_t(self.norm1_t(x), T)
        return x + self.mlp_t(self.norm2_t(x))

    def forward(self, x, T):
        return self.t(self.s(x, T), T) if self.order == "st" else self.s(self.t(x, T), T)


class DST(nn.Module):
    def __init__(self, dim, mlp, depth=5, heads=8, rep=512, maxlen=243):
        super().__init__()
        self.joints_embed = nn.Linear(3, dim)
        self.blocks_st = nn.ModuleList([Block(dim, heads, mlp, "st") for _ in range(depth)])
        self.blocks_ts = nn.ModuleList([Block(dim, heads, mlp, "ts") for _ in range(depth)])
        self.norm = nn.LayerNorm(dim, eps=1e-6)
        self.pre_logits = nn.Sequential()
        self.pre_logits.add_module("fc", nn.Linear(dim, rep))
        self.pre_logits.add_module("act", nn.Tanh())
        self.head = nn.Linear(rep, 3)
        self.temp_embed = nn.Parameter(torch.zeros(1, maxlen, 1, dim))
        self.pos_embed = nn.Parameter(torch.zeros(1, 17, dim))
        self.ts_attn = nn.ModuleList([nn.Linear(dim * 2, 2) for _ in range(depth)])

    def forward(self, x):
        B, T, J, C = x.shape
        x = self.joints_embed(x.reshape(-1, J, C)) + self.pos_embed
        x = (x.reshape(B, T, J, -1) + self.temp_embed[:, :T]).reshape(B * T, J, -1)
        for st, ts, at in zip(self.blocks_st, self.blocks_ts, self.ts_attn):
            a, b = st(x, T), ts(x, T)
            al = at(torch.cat([a, b], -1)).softmax(-1)
            x = a * al[..., :1] + b * al[..., 1:]
        x = self.norm(x).reshape(B, T, J, -1)
        return self.head(self.pre_logits(x))


_cache = {}


def load(name, device="cpu"):
    if name not in _cache:
        m = DST(CFG[name]["dim"], CFG[name]["mlp"])
        sd = torch.load(os.path.join(W, name + ".bin"), map_location="cpu", weights_only=True)["model_pos"]
        m.load_state_dict({k.replace("module.", ""): v for k, v in sd.items()})
        _cache[name] = m.eval().to(device)
    return _cache[name]


def halpe_to_h36m(x):
    """x: (T, 26, 3) halpe26 xy+conf -> (T, 17, 3)"""
    y = np.zeros((x.shape[0], 17, 3), np.float32)
    for d, s in enumerate([19, 12, 14, 16, 11, 13, 15, None, 18, 0, 17, 5, 7, 9, 6, 8, 10]):
        if s is not None:
            y[:, d] = x[:, s]
    y[:, 7] = 0.5 * (x[:, 18] + x[:, 19])
    return y


def lift(h26, name="ft_h36m", device="cpu", smooth=True):
    """h26: (T,26,3) pixels+conf (halpe order). Returns (T,17,3) in pixel units, camera axes
    (x right, y down, z away), hip-relative depth; x,y are in the input pixel frame."""
    m = load(name, device)
    k = halpe_to_h36m(h26)
    T = len(k)
    good = k[..., 2] > 0.3
    pts = k[..., :2][good]
    lo, hi = pts.min(0), pts.max(0)
    scale = float((hi - lo).max())
    off = (lo + hi - scale) / 2
    z = k.copy()
    z[..., :2] = (k[..., :2] - off) / scale * 2 - 1
    z[..., 2] = np.clip(z[..., 2], 0, 1)
    out = np.zeros((T, 17, 3), np.float32)
    cnt = np.zeros((T, 1, 1), np.float32)
    starts = [0] if T <= 243 else list(range(0, T - 243 + 1, 81)) + [T - 243]
    for s in starts:
        c = torch.from_numpy(z[s:s + 243][None]).to(device)
        with torch.no_grad():
            p = m(c)
            f = c.clone()
            f[..., 0] *= -1
            f = f[:, :, H36M_FLIP]
            q = m(f)[:, :, H36M_FLIP]
            q = q.clone()
            q[..., 0] *= -1
            p = (p + q) / 2
        out[s:s + 243] += p[0].cpu().numpy()
        cnt[s:s + 243] += 1
    out /= cnt
    out[..., :3] *= scale / 2
    out[..., :2] += off + scale / 2 if name != "ft_h36m" else 0
    out[..., 2] -= out[:, :1, 2]
    return out
