#!/usr/bin/env python3
"""The sound of a tape (a run kept as its buttons), rendered inside the engine with a tiny picture: wav, the three stems, the events.

  .venv/bin/python -I tools/audio/render_sound.py TAPE.json OUT_DIR [--secs 20] [--game work/snap/sound] [--track NAME] [--name NAME] [--live] [-- extra game options]

Writes OUT_DIR/NAME.wav (what is heard), NAME_skate.wav, NAME_place.wav, NAME_music.wav (each bus before its volume setting), NAME.json (events,
with the number of the picture they happened in: 60 a second, as in the wav), NAME_played.json (which recording was played when, for repeats.py). The
film itself is thrown away. Where no window can be opened it is drawn without one (tools/film/EMBEDDED.md); one turn of tools/gpu.py for each run.
--bare: also OUT_DIR/NAME_bare.wav, what is heard without music (skating and place as the settings have them): for a sound pair (rounds/02/handoff/no_music_stretches.md).
--live: no window is opened; the game goes at its own pace (a minute takes a minute) and what is heard is put together from the three stems and the
volumes of the settings. Its moments are within a picture or two of those in NAME.json, no nearer: for listening, not for mix_check.py.
The game must be a frozen copy under work/snap (tools/snap.sh): a small override.cfg is put there so that pictures are 160 x 90.
"""
import argparse, base64, json, os, subprocess, sys, tempfile, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OVERRIDE = """[display]
window/size/viewport_width=160
window/size/viewport_height=90
window/stretch/mode="disabled"
window/dpi/allow_hidpi=false

[editor]
movie_writer/mjpeg_quality=0.05

[rendering]
anti_aliasing/quality/msaa_3d=0
lights_and_shadows/directional_shadow/size=256
"""


def cut(tape, secs):
    d = json.load(open(tape))
    if secs:
        raw = base64.b64decode(d["tape"])
        d["tape"] = base64.b64encode(raw[: int(secs * 120) * 3]).decode()
    d.pop("lines", None)
    return d


SETTINGS = {"skate": -1.8, "place": -1.8, "music": -6.2}     # dB, as the game has them when nobody changes them


def heard(d):
    """What is heard, from the stems of a live run: the settings' volumes, the limiter's ceiling (not the 2 dB that Master gives everything: here they
    would be cut off, where the game's limiter only lowers)."""
    import numpy as np
    import soundfile as sf
    out = None
    for k, db in SETTINGS.items():
        x, sr = sf.read(Path(d) / (k + ".wav"), always_2d=True)
        x = x * 10 ** (db / 20)
        n = len(x) if out is None else min(len(out), len(x))
        out = x[:n] if out is None else out[:n] + x[:n]
    c = 10 ** (-1 / 20)
    return np.clip(out, -c, c), sr


def command(how, avi, tail, live=False):
    """how: the words of `tools/play.py how`, the game's program with its path, drawn in a window or without one."""
    if live:
        return list(how[:3]) + ["--headless", "--max-fps", "60", "--"] + list(tail) + ["--mix=1"]
    return list(how) + ["--write-movie", str(avi), "--fixed-fps", "60", "--resolution", "160x90", "--windowed", "--"] + list(tail)


def words(game):
    r = subprocess.run([sys.executable, str(ROOT / "tools/play.py"), "how", "--embedded"], env={**os.environ, "PLAY_GAME": str(game)}, capture_output=True, text=True, check=True)
    return r.stdout.split("\n")[:-1]


def render(tape, out, name, secs=None, game=None, track="", extra=(), live=False, bare_=False):
    game = Path(game or ROOT / "work/snap/sound").resolve()
    if (ROOT / "work/snap").resolve() not in game.parents:
        raise SystemExit("the game to render from must be a frozen copy under work/snap")
    ov = game / "override.cfg"
    if not ov.exists():
        ov.write_text(OVERRIDE)
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="snd_", dir=out))
    try:
        t = tmp / "tape.json"
        json.dump(cut(tape, secs), open(t, "w"))
        avi = tmp / "m.avi"
        tail = [f"--tape={t}", "--nosave=1", "--windowed=1", "--art=0", "--tape_stop=1", "--tape_tail=0.4", f"--log={out / (name + '.json')}", f"--stems={tmp / 'stems'}"]
        tail += ([f"--track={track}"] if track else []) + (["--nomusic=1"] if bare_ else []) + list(extra)
        cmd = command(words(game), avi, tail, live)
        if not live:
            cmd = [sys.executable, str(ROOT / "tools/gpu.py"), "run", "--what", "sound of " + name, "--"] + cmd
        r = subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if not (live or avi.exists()) or not (tmp / "stems/skate.wav").exists():
            raise SystemExit("no sound came out:\n" + r.stdout[-1500:] + r.stderr[-1500:])
        if live:
            import soundfile as sf
            x, sr = heard(tmp / "stems")
            sf.write(out / (name + ".wav"), x, sr, subtype="PCM_16")
        else:
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(avi), "-vn", "-c:a", "pcm_s16le", str(out / (name + ".wav"))], check=True)
        for s in ("skate", "place", "music"):
            shutil.move(str(tmp / "stems" / (s + ".wav")), str(out / f"{name}_{s}.wav"))
        if (tmp / "stems/played.json").exists():
            shutil.move(str(tmp / "stems/played.json"), str(out / f"{name}_played.json"))
        bad = [l for l in (r.stdout + r.stderr).splitlines() if "ERROR" in l or "SCRIPT" in l]
        return bad
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def bare(out, name):
    """NAME_bare.wav: what is heard without music and without the limiter, as the settings have skating and place."""
    import numpy as np
    import soundfile as sf
    y = []
    for k in ("skate", "place"):
        x, sr = sf.read(Path(out) / f"{name}_{k}.wav", always_2d=True)
        y.append(x * 10 ** (SETTINGS[k] / 20))
    n = min(map(len, y))
    x = y[0][:n] + y[1][:n]
    peak = float(np.abs(x).max())
    sf.write(Path(out) / f"{name}_bare.wav", x * min(1.0, 0.98 / max(peak, 1e-9)), sr, subtype="PCM_16")
    return Path(out) / f"{name}_bare.wav"


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("tape")
    ap.add_argument("out")
    ap.add_argument("--secs", type=float, default=0.0)
    ap.add_argument("--game", default="")
    ap.add_argument("--track", default="")
    ap.add_argument("--name", default="")
    ap.add_argument("--live", action="store_true")
    ap.add_argument("--bare", action="store_true")
    ap.add_argument("extra", nargs="*")
    a = ap.parse_args()
    bad = render(a.tape, a.out, a.name or Path(a.tape).stem, a.secs or None, a.game or None, a.track, a.extra, a.live, a.bare)
    if a.bare:
        print(bare(a.out, a.name or Path(a.tape).stem))
    print(a.name or Path(a.tape).stem, "done", bad[:5])
