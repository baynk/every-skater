#!/usr/bin/env python3
"""Write research/listening_model.md from research/listening_model_results.json and the library's scores.

Usage: .venv/bin/python -I tools/audio/listen_report.py
"""
import json
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
R = json.load(open(ROOT / "research/listening_model_results.json"))
man = json.load(open(ROOT / "game/audio/sfx_manifest.json"))
Q = ("skating vs other real sounds", "real skating vs synthetic", "real skating vs game audio", "real skating vs everything")
row = {(t["model"], t["clips"]): t for t in R["table"]}
n = R["n"]
o = []
w = o.append
probe_l, probe_s = row[("probe (held-out sources)", "long")], row[("probe (held-out sources)", "short")]
LAB = {"long": "5 s", "short": "0.9 s", "tiny": "0.28 s, event alone"}
has_tiny = ("probe (held-out sources)", "tiny") in row
probe_t = row.get(("probe (held-out sources)", "tiny"))
cell = lambda t, q: f"{t[q]['auc']:.3f} [{t[q]['ci'][0]:.2f}, {t[q]['ci'][1]:.2f}]" if q in t else "not enough"

w("# Listening model\n")
w("Written by `tools/audio/listen_report.py` from `research/listening_model_results.json`. Every number below comes from that file or the manifest.\n")
w("## How to call it\n")
w("""```
.venv/bin/python -I tools/audio/listen.py a.wav b.wav              # one line per file
.venv/bin/python -I tools/audio/listen.py --json out.json *.wav    # machine readable ("-" = stdout)
.venv/bin/python -I tools/audio/listen.py --describe a.wav         # adds a sentence from the audio LLM (see below: not trusted, weights deleted)
```
For each file: `p_real_skate`, `p_other`, `p_synth`, `p_game` (they add up to 1), a verdict, AudioSet tags, and a description made of the closest phrases and top tags. About 10 s to load, then well under a second per 5 s of sound when the GPU is free. Long files are heard in 5 s windows. Everything runs on this Mac with no network.

From Python: `from listen import listen; listen([paths])`.
""")
w("## What it is\n")
w("Three open models hear the sound: the Audio Spectrogram Transformer trained on AudioSet (it has a Skateboard class) and two CLAP encoders (unfused and larger general). A four-way linear classifier (real skating, other real sound, synthetic, video game) sits on their embeddings: `tools/audio/listen_probe.npz`.\n")
w("## The test\n")
w(f"""{sum(n['long'].values())} clips of 5 s and {sum(n['short'].values())} single events of 0.9 s. No label came from a listening model: they come from the recordists' own titles, from FSD50K's human annotators, from how the clip was made (synthetic), and for the tapes and games from me (the agent) looking at the picture without the sound:

| | 5 s | 0.9 s events | where from |
|---|---|---|---|
| real skating | {n['long']['real']} | {n['short']['real']} | the `raw-*` tapes in refs/clips (5 s windows where a rider is on screen), Freesound clips whose human-checked FSD50K label is Skateboard, named one-shots |
| other real sounds | {n['long']['other']} | {n['short']['other']} | FSD50K, human-checked: hammers, doors, bikes, trains, trolleys, dishes, footsteps, clatter, wind, plus the talking-only parts of the same tapes |
| synthetic | {n['long']['synth']} | {n['short']['synth']} | my own numpy imitations: filtered-noise rolls, clicks, grinds, screeches, in 12 families |
| skateboarding games | {n['long']['game']} | {n['short']['game']} | Skate 3, Skater XL, THPS 1-4 remakes, THPS 2, Thrasher, in windows where the tagger hears little music (Music below 0.22) and the picture shows play |

Blind: files have random hex names and a random order, and the scoring step is the only one that opens the labels. Every clip was low-passed at 14 kHz, put through one AAC round trip and set to the same peak, so that bandwidth, codec and level could not give the answer away. `listen.py` does the same to what it hears.

{"The single events were heard twice: with their surroundings (0.9 s) and alone (0.28 s, faded like a cut one-shot), because the library is made of the second kind." if has_tiny else ""}

The classifier is always scored on sources it was not trained on (10 folds, grouped by recordist, tape, game or synth family; its one setting chosen inside the training part). Prompts for the zero-shot rows were fixed before any result was seen. Intervals are 95 %, resampling whole sources.
""")
w("## Result\n")
w("Area under the ROC curve (1 = perfect, 0.5 = coin toss) for real skating against:\n")
w("| Model | Clips | other real sounds | my synthetic imitations | game audio | all three | balanced accuracy |\n|---|---|---|---|---|---|---|")
for t in R["table"]:
    w(f"| {t['model']} | {LAB[t['clips']]} | " + " | ".join(cell(t, q) for q in Q) + f" | {t['accuracy']['balanced'] if 'accuracy' in t else ''} |")
w("")
al, as_ = probe_l["accuracy"], probe_s["accuracy"]
w(f"The classifier calls {al['skating_called_skating']:.0%} of 5 s skating clips skating and {al['rest_called_not_skating']:.0%} of the rest not skating; for single events {as_['skating_called_skating']:.0%} and {as_['rest_called_not_skating']:.0%}" + (f"; for events alone {probe_t['accuracy']['skating_called_skating']:.0%} and {probe_t['accuracy']['rest_called_not_skating']:.0%}" if has_tiny else "") + ".\n")
w("Confusion, held-out sources (rows: truth; columns: answer):\n")
for nm, t in (("5 s", probe_l), ("0.9 s events", probe_s)) + ((("0.28 s, events alone", probe_t),) if has_tiny else ()):
    w(f"{nm}\n\n| | real skating | other real | synthetic | game |\n|---|---|---|---|---|")
    for c, r in zip(("real skating", "other real", "synthetic", "game"), t["confusion"]):
        w(f"| {c} | " + " | ".join(map(str, r)) + " |")
    w("")
g = [x for x in R["probe_wrong_examples"] if x[0] == "game" and x[1] == "real"]
st, sc = R["study_tapes_only_vs_other_real"]["probe (held-out sources)"], R["study_tapes_only_vs_other_real"]["CLAP both, prompts"]
sk3 = sum("skate3" in x[4] for x in g)
n_game = sum(v["game"] for v in n.values())
beds = [f for f in man["files"] if f["kind"] == "bed"]
top = lambda f: max(("p_real_skate", "p_other", "p_synth", "p_game"), key=lambda k: f["listen"][k])
bed_syn = sorted(Path(f["file"]).stem for f in beds if top(f) == "p_synth")
tiny_line = (f"- **A single impact cut out of its surroundings is the hardest case**: AUC {probe_t[Q[0]]['auc']:.2f} against other real sounds and {probe_t['accuracy']['skating_called_skating']:.0%} of skating events recognised, against {probe_s[Q[0]]['auc']:.2f} and {as_['skating_called_skating']:.0%} with 0.9 s around them. A tail pop cut to 0.1 s is shorter still. So for the library the score of the recording around a cut counts for more than the score of the cut alone (both are in the manifest)."
             if has_tiny else "- **Very short clips alone are outside what was tested.**")
w("## What to trust, and what not\n")
w(f"""- **It tells skating from other real sounds**, and from crude synthesis, on recordings it has never heard.
- **Game audio is the weak spot.** {len(g)} of {n_game} game clips (the same moments heard at {len(n)} lengths) were called real skating, {sk3} of them from Skate 3, whose effects are themselves recordings of real boards. Only six game videos were available, so the interval is wide. A pass against game audio means little more than "not obviously a game".
- **"Synthetic" here means my own imitations.** Good foley or a good sample-based synth was not tested. An AUC of 1.00 says it rejects filtered noise and clicks, no more.
- **It cannot say whether a mix is realistic.** A game that plays real recordings in the wrong places will still score as real skating.
{tiny_line}
- **Not for ambience.** {len(bed_syn)} of the {len(beds)} real ambience beds ({", ".join(bed_syn)}) come out as "synthetic": steady water and wind look like filtered noise to it.
- One of the recordings labelled real skating (`fs_746602`, one of {n['long']['real']} long clips and one of {n['short']['real']} events) was later kept out of the library because its author does not say how the sounds were made. It stays in the test as it was labelled beforehand.
- CLAP unfused was trained on LAION-630k, which includes Freesound sounds up to about id 632,000, so it may have seen some of the Freesound positives. The `raw-*` tapes cannot be in it: with only those as positives ({st['n_real']} clips) against {st['n_other']} other real 5 s clips from elsewhere, the AUC is {st['auc']:.3f} for the classifier and {sc['auc']:.3f} for the two CLAPs alone.
""")
if ("Qwen2.5-Omni-7B, question", "long") in row:
    a, b = row[("Qwen2.5-Omni-7B, question", "long")], row[("Qwen2.5-Omni-7B, question", "short")]
    w("## The audio LLM (Qwen2.5-Omni-7B, 4 bit, llama.cpp) was tried and lost\n")
    w(f"It runs on this Mac (about 6 GB, 5 to 10 s a clip with the machine busy). Asked the same four-way question blind on {a[Q[3]]['n']} of the 5 s clips and {b[Q[3]]['n']} of the events, it reached AUC {a[Q[0]]['auc']:.2f} against other real sounds on 5 s clips and {b[Q[0]]['auc']:.2f} on single events, which is no better than guessing: it calls most single impacts computer-generated. It is not used for any verdict, and its weights (5.8 GB, Qwen Research Licence) were deleted to keep the folder under its limit. `tools/audio/get_models.py omni` fetches them again for `--describe`.\n")
    d = R.get("free_descriptions_by_audio_llm")
    if d:
        w("Free descriptions (blind): how often it mentioned a skateboard.\n\n| Truth | Clips | Mentions a skateboard |\n|---|---|---|")
        for k, v in d.items():
            w(f"| {k} | {v['n']} | {v['mentions_skateboard']} |")
        w("\nSo a description from it is a hint at best.\n")
w("## The library, scored\n")
w("`p` is the cut alone, `p in context` the 0.9 s (one-shots) or 5 s (loops) of the original recording around it. For recordists who also appear in the test set the classifier was refitted without them first.\n")
w("| Category | Files | mean p | mean p in context | files with p in context below 0.5 |\n|---|---|---|---|---|")
by = defaultdict(list)
for f in man["files"]:
    by[f["category"]].append(f)
for c, fs in by.items():
    k = sum(f["skating"] for f in fs)
    tag = "" if k == len(fs) else " (not skating)" if k == 0 else f" ({len(fs) - k} of {len(fs)} not skating)"
    p = [f["listen"]["p_real_skate"] for f in fs]
    q = [f["listen"]["p_real_skate_in_context"] for f in fs]
    w(f"| {c}{tag} | {len(fs)} | {sum(p) / len(p):.2f} | {sum(q) / len(q):.2f} | {sum(v < .5 for v in q)} |")
low = [f for f in man["files"] if f["skating"] and f["listen"]["p_real_skate_in_context"] < 0.5 and f["listen"]["p_real_skate"] < 0.5]
w(f"\nSkating files that stay below 0.5 both ways ({len(low)}): kept only where the recordist's own title names skateboarding and the spectrogram shows the event; each is listed here so that a person can overrule it.\n")
for f in low:
    w(f"- {Path(f['file']).name}: p {f['listen']['p_real_skate']:.2f}, in context {f['listen']['p_real_skate_in_context']:.2f}, sounds like \"{f['listen']['sounds_like']}\"; `{f['source_id']}` \"{f['source_title']}\"" + (f"; {f['note']}" if f["note"] else ""))
w("\n## Rerun\n")
w("""```
.venv/bin/python -I tools/audio/get_models.py clap larger ast       # weights, 1.7 GB, ungated
.venv/bin/python -I tools/audio/fetch_testneg.py                    # non-skating test sounds
.venv/bin/python -I tools/audio/synth_imitations.py                 # synthetic imitations
.venv/bin/python -I tools/audio/testset.py                          # blind files + truth.json
.venv/bin/python -I tools/audio/validate_listen.py embed
.venv/bin/python -I tools/audio/validate_listen.py embed_tiny
.venv/bin/python -I tools/audio/validate_listen.py omni 260         # optional, needs get_models.py omni
.venv/bin/python -I tools/audio/validate_listen.py describe 12      # optional
.venv/bin/python -I tools/audio/validate_listen.py score
.venv/bin/python -I tools/audio/listen_report.py
.venv/bin/python -m pytest -q tools/audio/tests/test_listen.py
```
""")
(ROOT / "research/listening_model.md").write_text("\n".join(o) + "\n")
print("written")
