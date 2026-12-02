#!/usr/bin/env python3
"""Fetch the audio-language models that are tried as listeners (open weights, no account), into work/models/lm:   .venv/bin/python -I tools/audio/get_lm.py NAME [NAME ...] | list | drop NAME
They are only heard with (llama.cpp, tools/audio/ask_lm.py), nothing of them ships. source.json beside each: address, revision, licence, sha256 as the hub says and as it came."""
import datetime, hashlib, json, sys
from pathlib import Path
import requests

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "work/models/lm"
MODELS = {
    "gemma4-e4b": ("ggml-org/gemma-4-E4B-it-GGUF", ["gemma-4-E4B-it-Q4_0.gguf", "mmproj-gemma-4-E4B-it-BF16.gguf"], "Apache-2.0", "google/gemma-4-E4B-it"),
    "gemma4-12b": ("ggml-org/gemma-4-12B-it-GGUF", ["gemma-4-12B-it-Q4_0.gguf", "mmproj-gemma-4-12B-it-BF16.gguf"], "Apache-2.0", "google/gemma-4-12B-it"),
    "qwen25-omni-7b": ("ggml-org/Qwen2.5-Omni-7B-GGUF", ["Qwen2.5-Omni-7B-Q4_K_M.gguf", "mmproj-Qwen2.5-Omni-7B-Q8_0.gguf"], "Apache-2.0", "Qwen/Qwen2.5-Omni-7B"),
    "qwen2-audio-7b": ("mradermacher/Qwen2-Audio-7B-Instruct-GGUF", ["Qwen2-Audio-7B-Instruct.Q4_K_M.gguf", "Qwen2-Audio-7B-Instruct.mmproj-f16.gguf"], "Apache-2.0", "Qwen/Qwen2-Audio-7B-Instruct"),
}


def fetch(name):
    repo, files, lic, base = MODELS[name]
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    info = requests.get("https://huggingface.co/api/models/%s?blobs=true" % repo, timeout=60).json()
    rev, sib = info["sha"], {s["rfilename"]: s for s in info["siblings"]}
    rec = dict(name=name, repository=repo, revision=rev, base_model=base, licence=lic, retrieved=datetime.date.today().isoformat(), files=[])
    for f in files:
        p, want = d / f, (sib[f].get("lfs") or {}).get("sha256")
        url = "https://huggingface.co/%s/resolve/%s/%s" % (repo, rev, f)
        if not p.exists():
            with requests.get(url, stream=True, timeout=120) as r:
                r.raise_for_status()
                h = hashlib.sha256()
                with open(str(p) + ".part", "wb") as o:
                    for b in r.iter_content(1 << 22):
                        o.write(b)
                        h.update(b)
            if want and h.hexdigest() != want:
                raise SystemExit("%s: it came as %s, the hub says %s" % (f, h.hexdigest(), want))
            Path(str(p) + ".part").rename(p)
        rec["files"].append(dict(file=f, url=url, bytes=p.stat().st_size, sha256=want))
        print(name, f, p.stat().st_size, flush=True)
    json.dump(rec, open(d / "source.json", "w"), indent=1)


if __name__ == "__main__":
    if sys.argv[1:2] == ["list"]:
        for n, v in MODELS.items():
            print(n, v[0], v[2], "here" if (OUT / n / "source.json").exists() else "")
    elif sys.argv[1:2] == ["drop"]:
        for n in sys.argv[2:]:
            for p in (OUT / n).glob("*.gguf"):          # (what it was stays written down)
                p.unlink()
    else:
        for n in sys.argv[1:]:
            fetch(n)
