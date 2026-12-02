#!/usr/bin/env python3
"""Blind validation of the listening model.

  .venv/bin/python -I tools/audio/validate_listen.py embed   # hears the blind files (names are hex, order random)
  .venv/bin/python -I tools/audio/validate_listen.py embed_tiny  # the single events again, 0.28 s, nothing around them
  .venv/bin/python -I tools/audio/validate_listen.py omni    # asks the audio LLM about each file, blind
  .venv/bin/python -I tools/audio/validate_listen.py describe 12   # free descriptions by the audio LLM
  .venv/bin/python -I tools/audio/validate_listen.py score   # only here are the labels opened; writes the numbers and the probe

The probe is always scored on recordings from sources (recordist, tape, game, synth family) it was not trained on:
10-fold cross-validation, grouped by source.
"""
import json, random, sys, time
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import alib
from listen import CLASSES, PROBE, Ears, Omni, probe_x, probe_predict, SKATE_TAG

T = alib.ROOT / "work/audio/testset"
OUT = alib.ROOT / "research/listening_model_results.json"

MC = ("Listen to the sound. Which one is it? A: a recording of real skateboarding (wheels rolling, a trick, a grind, a board landing). "
      "B: a recording of some other real thing, not skateboarding. C: a synthesized, computer-generated sound. D: audio from a video game. Answer with one letter.")


def embed():
    fs = sorted((T / "blind").glob("*.wav"))
    random.Random(5).shuffle(fs)
    ears = Ears()
    acc = {k: [] for k in ("tags", "ast", "unf", "gen", "zu", "zg")}
    t = time.time()
    for i in range(0, len(fs), 16):
        f = ears.embed([alib.load(p) for p in fs[i:i + 16]])
        z = ears.zero_shot(f)
        for k in ("tags", "ast", "unf", "gen"):
            acc[k].append(f[k])
        acc["zu"].append(z["unf"])
        acc["zg"].append(z["gen"])
        print(i, len(fs), round(time.time() - t), flush=True)
    np.savez(T / "feats.npz", names=np.array([p.stem for p in fs]), labels=np.array(ears.tag.labels), **{k: np.concatenate(v).astype(np.float32) for k, v in acc.items()})


def tiny(x):
    """The event alone: 0.28 s around the onset of a 0.9 s test clip, the length and edges of a cut one-shot."""
    return alib.peak_norm(alib.fade(x[int(0.03 * 48000):int(0.31 * 48000)], 0.004, 0.06), -3)


def embed_tiny():
    """The 0.9 s events again with everything around the event removed."""
    truth = json.load(open(T / "truth.json"))  # only to know which files are single events
    fs = sorted(f for f in (T / "blind").glob("*.wav") if truth[f.stem]["kind"] == "short")
    random.Random(7).shuffle(fs)
    ears = Ears()
    acc = {k: [] for k in ("tags", "ast", "unf", "gen", "zu", "zg")}
    t = time.time()
    for i in range(0, len(fs), 16):
        f = ears.embed([tiny(alib.load(p)) for p in fs[i:i + 16]])
        z = ears.zero_shot(f)
        for k in ("tags", "ast", "unf", "gen"):
            acc[k].append(f[k])
        acc["zu"].append(z["unf"])
        acc["zg"].append(z["gen"])
        print(i, len(fs), round(time.time() - t), flush=True)
    np.savez(T / "feats_tiny.npz", names=np.array([p.stem for p in fs]), labels=np.array(ears.tag.labels), **{k: np.concatenate(v).astype(np.float32) for k, v in acc.items()})


def load_feats():
    """All embeddings with their labels: names, y, group, kind (long, short, tiny), features."""
    truth = json.load(open(T / "truth.json"))
    d = {k: v for k, v in np.load(T / "feats.npz", allow_pickle=False).items()}
    names = list(d["names"])
    kind = [truth[n]["kind"] for n in names]
    if (T / "feats_tiny.npz").exists():
        e = np.load(T / "feats_tiny.npz", allow_pickle=False)
        for k in ("tags", "ast", "unf", "gen", "zu", "zg"):
            d[k] = np.concatenate([d[k], e[k]])
        names += list(e["names"])
        kind += ["tiny"] * len(e["names"])
    y = np.array([CLASSES.index(truth[n]["truth"]) for n in names])
    g = np.array([truth[n]["group"] for n in names])
    return truth, d, names, y, g, np.array(kind)


def omni(limit=None):
    fs = sorted((T / "blind").glob("*.wav"))
    random.Random(6).shuffle(fs)
    p = T / "omni.json"
    done = json.load(open(p)) if p.exists() else {}
    with Omni() as o:
        t = time.time()
        for i, f in enumerate(fs[:limit] if limit else fs):
            if f.stem in done:
                continue
            try:
                txt, lp = o.ask(alib.load(f), MC, max_tokens=2, logprobs=True)
                d = {}
                for c in (lp or {}).get("content", [])[:1]:
                    for q in c["top_logprobs"]:
                        k = q["token"].strip().upper()[:1]
                        if k in "ABCD" and q["token"].strip().upper() in ("A", "B", "C", "D"):
                            d[k] = d.get(k, 0) + float(np.exp(q["logprob"]))
                done[f.stem] = dict(answer=txt.strip()[:40], p=d)
            except Exception as e:
                done[f.stem] = dict(error=str(e)[:200])
            if i % 20 == 0:
                print(i, len(fs), round(time.time() - t), done[f.stem], flush=True)
                json.dump(done, open(p, "w"))
        json.dump(done, open(p, "w"))


def describe(n=20):
    """Free description by the audio LLM of n blind clips per class and length, kept as it was said."""
    from listen import DESCRIBE
    truth = json.load(open(T / "truth.json"))  # only to take the same number from each class; the labels are not shown to the model
    p = T / "omni_desc.json"
    done = json.load(open(p)) if p.exists() else {}
    pick = []
    for c in CLASSES:
        for kd in ("long", "short"):
            k = sorted(h for h, v in truth.items() if v["truth"] == c and v["kind"] == kd)
            random.Random(9).shuffle(k)
            pick += k[:n]
    random.Random(10).shuffle(pick)
    with Omni() as o:
        t = time.time()
        for i, h in enumerate(pick):
            if h not in done:
                try:
                    done[h] = o.ask(alib.load(T / f"blind/{h}.wav"), DESCRIBE, max_tokens=70).strip()
                except Exception as e:
                    print("failed", h, str(e)[:100])
            if i % 10 == 0:
                print(i, len(pick), round(time.time() - t), done.get(h, "")[:100], flush=True)
                json.dump(done, open(p, "w"), indent=1, ensure_ascii=False)
    json.dump(done, open(p, "w"), indent=1, ensure_ascii=False)


def fit(X, y, C):
    from sklearn.linear_model import LogisticRegression
    mu, sd = X.mean(0), X.std(0) + 1e-6
    m = LogisticRegression(C=C, max_iter=600, class_weight="balanced").fit((X - mu) / sd, y)
    return dict(mu=mu, sd=sd, W=m.coef_, b=m.intercept_)


def auc(s, pos):
    from sklearn.metrics import roc_auc_score
    return float(roc_auc_score(pos, s)) if 0 < pos.sum() < len(pos) else float("nan")


def boot(s, pos, groups, n=300):
    """95% interval of the AUC, resampling whole sources."""
    r = np.random.default_rng(0)
    if len(groups) == 0 or pos.sum() in (0, len(pos)):
        return [float("nan")] * 2
    ug = np.unique(groups)
    where = {g: np.where(groups == g)[0] for g in ug}
    v = []
    for _ in range(n):
        ix = np.concatenate([where[g] for g in r.choice(ug, len(ug))])
        if 0 < pos[ix].sum() < len(ix):
            v.append(auc(s[ix], pos[ix]))
    return [round(float(np.percentile(v, q)), 3) for q in (2.5, 97.5)]


def score():
    from sklearn.model_selection import StratifiedGroupKFold
    truth, d, names, y, g, kind = load_feats()
    lab = list(d["labels"])
    KINDS = [k for k in ("long", "short", "tiny") if (kind == k).any()]
    X = probe_x({k: d[k] for k in ("ast", "unf", "gen")}, None)
    # choose C on grouped folds of the training part only (nested), from a small grid
    Cs = [0.0003, 0.001, 0.003, 0.01, 0.03, 0.1]  # first run stopped at 0.01 and every fold chose the edge, so the grid was extended

    def held_out(use):
        """Every clip scored by a probe that saw no clip of its source, trained only on the clips in `use`."""
        P, used = np.zeros((len(y), 4)), []
        for tr, te in StratifiedGroupKFold(10, shuffle=True, random_state=3).split(X, y, g):
            tr = tr[use[tr]]
            best = None
            for C in Cs:
                s = []
                for a, b in StratifiedGroupKFold(4, shuffle=True, random_state=1).split(X[tr], y[tr], g[tr]):
                    if len(set(y[tr][a])) < 4:
                        continue
                    p = probe_predict(X[tr][b], fit(X[tr][a], y[tr][a], C))
                    s.append(-np.mean(np.log(p[np.arange(len(b)), y[tr][b]] + 1e-6)))
                if best is None or np.mean(s) < best[0]:
                    best = (np.mean(s), C)
            used.append(best[1])
            P[te] = probe_predict(X[te], fit(X[tr], y[tr], best[1]))
        return P, used

    Pp, used = held_out(kind != "tiny")
    WITH = "probe trained on isolated events too"
    S = {"tagger: P(Skateboard)": d["tags"][:, lab.index(SKATE_TAG)], "CLAP unfused, prompts": None, "CLAP general, prompts": None, "CLAP both, prompts": None, "probe (held-out sources)": None}
    Z = {"CLAP unfused, prompts": d["zu"], "CLAP general, prompts": d["zg"], "CLAP both, prompts": (d["zu"] + d["zg"]) / 2, "probe (held-out sources)": Pp}
    if "tiny" in KINDS:  # would training on the isolated events as well help? (it did not, so the kept probe is the simpler one)
        Z[WITH], S[WITH] = held_out(np.ones(len(y), bool))[0], None
    om = T / "omni.json"
    if om.exists():
        o = json.load(open(om))
        Z["Qwen2.5-Omni-7B, question"] = np.array([[o.get(n, {}).get("p", {}).get(c, 0.0) for c in "ABCD"] for n in names])
        S["Qwen2.5-Omni-7B, question"] = None
        has = np.array(["p" in o.get(n, {}) for n in names])
    res = dict(n={k: {c: int(((y == i) & (kind == k)).sum()) for i, c in enumerate(CLASSES)} for k in KINDS}, C=used, table=[])
    for name in S:
        for kd in KINDS:
            if name.startswith("Qwen") and kd == "tiny":
                continue
            row = dict(model=name, clips=kd)  # clips: 5 s windows ("long"), one event of 0.9 s ("short"), the event alone, 0.28 s ("tiny")
            ok = kind == kd
            if name.startswith("Qwen"):
                ok &= has
            for q, other in (("skating vs other real sounds", [1]), ("real skating vs synthetic", [2]), ("real skating vs game audio", [3]), ("real skating vs everything", [1, 2, 3])):
                m = ok & ((y == 0) | np.isin(y, other))
                if min((y[m] == 0).sum(), (y[m] != 0).sum()) < 8:
                    continue  # too few answered so far to report
                if name in Z and Z[name] is not None:
                    z = Z[name]
                    num, den = z[:, 0], z[:, other].sum(1)
                    s = np.log(num + 1e-9) - np.log(den + 1e-9)
                else:
                    s = S[name]
                pos = (y == 0).astype(int)
                row[q] = dict(auc=round(auc(s[m], pos[m]), 3), ci=boot(s[m], pos[m], g[m]), n=int(m.sum()))
                if name in Z and Z[name] is not None and len(other) == 3:
                    pr = np.argmax(Z[name], axis=1)
                    pos_ok = np.mean(pr[m & (y == 0)] == 0)
                    neg_ok = np.mean(pr[m & (y != 0)] != 0)
                    row["accuracy"] = dict(skating_called_skating=round(float(pos_ok), 3), rest_called_not_skating=round(float(neg_ok), 3), balanced=round(float((pos_ok + neg_ok) / 2), 3))
                    row["confusion"] = [[int(((y == a) & (pr == b) & ok).sum()) for b in range(4)] for a in range(4)]
            res["table"].append(row)
    # the study tapes alone as positives: no Freesound recording among them, so nothing CLAP could have been trained on
    raw = np.array([x.startswith("raw-") for x in g])
    m = (kind == "long") & (((y == 0) & raw) | ((y == 1) & ~raw))
    res["study_tapes_only_vs_other_real"] = {}
    for name in S:
        if name.startswith("Qwen"):
            continue
        s = np.log(Z[name][:, 0] + 1e-9) - np.log(Z[name][:, 1] + 1e-9) if name in Z and Z[name] is not None else S[name]
        res["study_tapes_only_vs_other_real"][name] = dict(auc=round(auc(s[m], (y[m] == 0).astype(int)), 3), n_real=int((y[m] == 0).sum()), n_other=int((y[m] == 1).sum()))
    print(res["study_tapes_only_vs_other_real"])
    dp = T / "omni_desc.json"
    if dp.exists():
        de = json.load(open(dp))
        res["free_descriptions_by_audio_llm"] = {
            f"{c} {kd}": dict(n=len(q), mentions_skateboard=sum("skate" in de[h].lower() for h in q))
            for c in CLASSES for kd in ("long", "short") for q in [[h for h in de if truth[h]["truth"] == c and truth[h]["kind"] == kd]] if q}
        res["free_description_examples"] = [(truth[h]["truth"], truth[h]["kind"], truth[h]["note"], de[h]) for h in list(de)[:24]]
        print(res["free_descriptions_by_audio_llm"])
    # final probe: trained on every 5 s and 0.9 s clip, saved for listen.py
    C = float(np.median(used))
    P = fit(X[kind != "tiny"], y[kind != "tiny"], C)
    np.savez(PROBE, **{k: v.astype(np.float32) for k, v in P.items()}, C=C)
    # where the probe is wrong (for the write-up)
    wrong = [(truth[n]["truth"], CLASSES[int(np.argmax(Pp[i]))], round(float(Pp[i, 0]), 2), str(kind[i]), truth[n]["note"]) for i, n in enumerate(names) if np.argmax(Pp[i]) != y[i]]
    res["probe_wrong_examples"] = wrong
    json.dump(res, open(OUT, "w"), indent=1, ensure_ascii=False)
    np.savez(T / "probe_cv.npz", names=np.array(names), p=Pp)
    print(res["n"], "C", used)
    for r in res["table"]:
        print(f"{r['model']:28s} {r['clips']:5s} " + " | ".join(f"{q.split(' vs ')[1][:10]} {r[q]['auc']:.3f} {r[q]['ci']}" for q in r if " vs " in q) + (f" | bal acc {r['accuracy']['balanced']}" if "accuracy" in r else ""))


if __name__ == "__main__":
    c = sys.argv[1]
    embed() if c == "embed" else embed_tiny() if c == "embed_tiny" else omni(int(sys.argv[2]) if len(sys.argv) > 2 else None) if c == "omni" else describe(int(sys.argv[2]) if len(sys.argv) > 2 else 20) if c == "describe" else score()
