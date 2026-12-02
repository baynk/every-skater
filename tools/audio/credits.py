#!/usr/bin/env python3
"""Write research/sources_sound.md from the manifest and every source.json, so that no credit is typed by hand.

Usage: .venv/bin/python -I tools/audio/credits.py [--game work/snap/NAME --out FILE]      (a frozen copy's library, written to FILE)
"""
import json, sys
from collections import defaultdict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cutlist import SHARE_ALIKE_OUT

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "assets_src/audio"
arg = lambda k, d: sys.argv[sys.argv.index(k) + 1] if k in sys.argv[1:-1] else d
man = json.load(open(ROOT / arg("--game", "game") / "audio/sfx_manifest.json"))
esc = lambda s: str(s or "").replace("|", "/").replace("\n", " ").strip()

src = {}
for d in sorted(BASE.iterdir()):
    sj = d / "source.json"
    if sj.exists():
        s = json.load(open(sj))
        src[s.get("source_id", d.name)] = s
by = defaultdict(list)
for f in man["files"]:
    by[f["source_id"]].append(f)


def names(fs):
    """pop_concrete_01, _02 ... grouped by category"""
    g = defaultdict(list)
    for f in fs:
        n = Path(f["file"]).stem
        g[n.rsplit("_", 1)[0]].append(n.rsplit("_", 1)[1])
    return "; ".join(f"{c} {', '.join(v)}" for c, v in g.items())


def author(s):
    return esc(s.get("author") or s.get("credit") or "unknown")


skate = {k for k, fs in by.items() if any(f["skating"] for f in fs)}
sa = sorted({f["source_id"] for f in man["files"] if "SA" in f["licence"] or "SA" in src[f["source_id"]]["licence"]})
if sa:
    raise SystemExit(f"share-alike recordings in the library: {sa}")
out = []
w = out.append
w("# Sound sources\n")
w("Written by `tools/audio/credits.py` from `game/audio/sfx_manifest.json` and the `source.json` beside every download in `assets_src/audio/`. Do not edit by hand.\n")
w(f"The library holds {len(man['files'])} files cut from {len(by)} recordings. {len(skate)} of those recordings are of skateboarding or of a skateboard; the others are people and places and are marked so here and in the manifest (`skating: false`).\n")
w("Nothing in the library comes from `refs/clips/`, from a game, or from a generator. Nothing in it is under a share-alike, non-commercial or no-derivatives licence: a video of a run syncs these recordings to pictures, which BY-SA counts as an adaptation, so share-alike recordings are kept out altogether (`build_library.py` stops if one is on the cut list).\n")
w("One thing in the library is not skateboarding and cannot be: somebody going into the river. Three cuts of two recordings of water (Freesound 386437 and 406773, CC0, both out of FSD50K), used for that fall only. (Until Nov 29 the river was silent.)")
w("Six free recordings of splashes (Freesound 148317, 195877, 280219, 280220, 364700, 378262, all CC0) were fetched and tried on 2026-11-26 and deleted the same day. No file in the game comes from them.\n")
w("## Licences used\n")
lc = defaultdict(int)
for k in by:
    lc[src[k]["licence"]] += 1
w("| Licence | Recordings | What it asks |\n|---|---|---|")
for l, n in sorted(lc.items(), key=lambda t: -t[1]):
    ask = "nothing" if l.startswith(("CC0", "Public")) else "credit, link to the licence, say it was changed"
    w(f"| {l} | {n} | {ask} |")
w("\nEvery file was changed: cut, high-passed, faded or looped, and levelled. The exact span and processing of each file is in the manifest.\n")
w("Many Freesound recordings were cut from the lossless copies in FSD50K (Fonseca, Favory, Pons, Font, Serra; dataset CC BY 4.0, each clip under its own licence). The rest were cut from Freesound's public HQ Ogg previews (about 192 kb/s); the manifest says which (`source_lossless`).\n")


def table(ks, with_files=True):
    w("| Id | " + ("Files | " if with_files else "") + "What | Author | Licence | URL | Retrieved |\n|---|" + ("---|" if with_files else "") + "---|---|---|---|---|")
    for k in ks:
        s = src[k]
        what = esc(s.get("title"))
        if s.get("description") and len(what) < 60:
            what += ": " + esc(s["description"])[:140]
        w(f"| `{k}` | " + (f"{names(by[k])} | " if with_files else "") + f"{what} | {author(s)} | [{s['licence']}]({s.get('licence_url')}) | {s.get('page')} | {s.get('retrieved')} |")
    w("")


w("## In the library: recordings of skateboarding\n")
table(sorted(skate))
w("## In the library: people and places (not skateboarding)\n")
table(sorted(set(by) - skate))
w("## Taken out of the library: share-alike\n")
w("These were cut for the first version of the library (2026-11-25) and came out of it the same day because of their licence. No file in the game comes from them.\n")
table(sorted(SHARE_ALIKE_OUT), False)
test = [k for k in src if k not in by and k not in SHARE_ALIKE_OUT and not src[k].get("pruned") and not src[k].get("refused") and k[:3] in ("fs_", "ia_", "wc_")]
w("## Downloaded and kept, not in the library\n")
w("Used for the listening model's labelled test, or kept as spare takes.\n")
table(sorted(test), False)
pr = [k for k in src if k not in by and k not in SHARE_ALIKE_OUT and src[k].get("pruned")]
w("## Downloaded, listened to or measured, then deleted\n")
w("Rejected (music, voices, wind, clipping, low sample rate, not skating, or a share-alike licence). The download script, the URL, the checksum and the licence are kept in each `source.json`, so any of them can be fetched again.\n")
table(sorted(pr), False)
rf = [k for k in src if src[k].get("refused")]
w("## Refused: licence not open enough\n")
w("| Id | Page | Reason |\n|---|---|---|")
for k in sorted(rf):
    w(f"| {k} | {src[k].get('page')} | {esc(src[k].get('refused'))} |")
w("""
## Places not used, and why

| Place | Why |
|---|---|
| Freesound search and API | robots.txt forbids /search, /browse and /apiv2, and originals need an account. Only single public pages and their public previews were read, slowly; candidates were found through open dataset indexes and a web search. |
| BigSoundBank | robots.txt forbids AI agents. |
| OpenGameArt | robots.txt forbids this kind of agent. |
| Sonniss GDC bundles | downloading means accepting a licence agreement on Ryan's behalf. |
| BBC Sound Effects | RemArc licence: non-commercial use only. |
| Pixabay, Mixkit | their own licences forbid or do not clearly allow redistribution as separate files, and Pixabay's downloads sit behind a log-in prompt. |
| Openverse | robots.txt forbids /v1/audio/ (one search was sent before that was read; none after). |
| Flickr, xeno-canto, Zenodo search | robots.txt forbids agents like this one. |
| DVIDS (US military, public domain) | its site answered with errors. |
| PeerTube, Sepia Search | no open-licence skate recording that was not already found elsewhere. |
| Vimeo | no Creative Commons skate video with an enabled download button was found without signing in. |
| Commercial skate videos marked "public domain" on the Internet Archive | the mark was put there by an uploader who does not own the film. |
| `refs/clips/real/raw-*`, `refs/clips/games/*` | no open licence confirmed: used only to test the listening model. |
""")
w("## Licences of the listening models (tools, not in the game)\n")
w("""| Model | Licence | URL |
|---|---|---|
| Audio Spectrogram Transformer, AudioSet (MIT/ast-finetuned-audioset-10-10-0.4593) | BSD 3-Clause | https://huggingface.co/MIT/ast-finetuned-audioset-10-10-0.4593 |
| CLAP, HTSAT unfused (laion/clap-htsat-unfused) | Apache 2.0 | https://huggingface.co/laion/clap-htsat-unfused |
| CLAP, larger general (laion/larger_clap_general) | Apache 2.0 | https://huggingface.co/laion/larger_clap_general |
| Qwen2.5-Omni-7B, Q4_K_M GGUF (ggml-org/Qwen2.5-Omni-7B-GGUF) | Apache 2.0 (its card; tested twice, deleted) | https://huggingface.co/ggml-org/Qwen2.5-Omni-7B-GGUF |
| Qwen2-Audio-7B-Instruct, Q4_K_M GGUF (mradermacher/Qwen2-Audio-7B-Instruct-GGUF) | Apache 2.0 (tested, not finished, deleted) | https://huggingface.co/mradermacher/Qwen2-Audio-7B-Instruct-GGUF |
| Gemma 4 E4B and 12B, Q4_0 GGUF (ggml-org/gemma-4-E4B-it-GGUF, ggml-org/gemma-4-12B-it-GGUF) | Apache 2.0 (downloaded, not used, deleted) | https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF |
| Audiobox Aesthetics (facebook/audiobox-aesthetics) | CC BY 4.0 (Meta; tested, did not pass) | https://huggingface.co/facebook/audiobox-aesthetics |
""")
(ROOT / arg("--out", "research/sources_sound.md")).write_text("\n".join(out) + "\n")
print(len(by), "in library,", len(test), "kept,", len(pr), "pruned,", len(rf), "refused")
