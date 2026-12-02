#!/usr/bin/env python3
"""The film of one whole run, with its sound: the game's own filmer, the skating, a song that ends when the last trick lands.

    one_run.py TAPE.json OUT.mp4 [--song write-it-down] [--db 0] [--secs 124] [--hud 1] [--size 1920x1080] [--land SECONDS] [--game DIR | --app PATH.app] [--part draw|encode] [--dry]

The song begins so that its last blow (SONGS, measured by tools/director/music_look.py and by ear of the numbers) comes when the last big trick
lands (--land: another moment). --dry says how it will be and renders nothing. Draws without a window (--embedded) and with the card's turn (tools/gpu.py);
start it through tools/heavy.py, in two parts when a turn is not long enough for both. What is before the first tick of the run (the loading) is cut off by the game's own log; the sound fades out
over the last second and a half, is not limited, and is made as loud or quiet as a whole that its true peak after AAC is -1.0 dBTP at most (measured; what came of it is in the line at the end).
"""
import argparse
import json
import os
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
# file (part of its name), the second of its last blow, how long it rings
SONGS = {"write-it-down": ("square-people-write-it-down", 185.17, 1.6),
         "my-always-mood": ("broke-for-free-my-always-mood", 188.4, 0.2)}

LEAD = 0.096                      # s of what is drawn before the run's first tick (the films of Nov 27: 5.5 to 6 pictures)


def last_landing(d):
    """When the last thing is landed that is not small, or the last of all."""
    ts = [t for t in d["tricks"] if t["full"] >= 15 and t["t1"] <= d["seconds"] + 12]
    big = [t for t in ts if t["full"] >= 250 and t["t1"] >= d["seconds"] - 12]
    return (big or ts)[-1]


def plan(d, song, land=None):
    name, blow, ring = SONGS[song]
    t = last_landing(d)
    at = t["t1"] if land is None else land
    return {"song": name, "from": round(blow - at - LEAD, 2), "lands": at, "trick": t["name"], "ring": ring}


def parse(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("tape")
    ap.add_argument("out")
    ap.add_argument("--song", default="write-it-down", choices=sorted(SONGS))
    ap.add_argument("--db", type=float, default=0.0)
    ap.add_argument("--secs", type=float, default=0.0, help="of the run (0: to three seconds after the last landing, 1.5 s after the horn at least)")
    ap.add_argument("--hud", default="1")
    ap.add_argument("--size", default="1920x1080", help="what is handed in; it is drawn at 1920x1080 whatever this says")
    ap.add_argument("--land", type=float, default=None)
    ap.add_argument("--game", default="", help="a copy of the game")
    ap.add_argument("--app", default="", help="... or an exported app: its pack, by this Mac's Godot")
    ap.add_argument("--part", default="both", choices=["both", "draw", "encode"], help="draw: OUT_raw.avi (about 6 minutes for two); encode: OUT of it")
    ap.add_argument("--crf", type=int, default=19)
    ap.add_argument("--maxrate", default="", help="e.g. 14M (then -bufsize is twice that); without: by --crf alone")
    ap.add_argument("--bitrate", default="", help="e.g. 14200k: two passes to that (about 218 MB for 121 s); the other way is by --crf")
    ap.add_argument("--keep_raw", action="store_true", help="the drawn film is not thrown away after it is encoded (other sizes are made of it)")
    ap.add_argument("--dry", action="store_true")
    return ap.parse_args(argv)


def raw(a):
    return os.path.splitext(os.path.abspath(a.out))[0] + "_raw.avi"


def log_of(a):
    return os.path.splitext(os.path.abspath(a.out))[0] + "_log.json"


def draw_command(a, p, secs, tape_secs, how):
    return [sys.executable, os.path.join(ROOT, "tools/gpu.py"), "run", "--what", "film of " + os.path.basename(a.tape), "--"] + how + [
        "--write-movie", raw(a), "--fixed-fps", "60", "--resolution", "1920x1080", "--windowed", "--", "--tape=" + os.path.abspath(a.tape), "--nosave=1", "--windowed=1", "--tape_stop=1", "--tape_tail=%.2f" % max(0.5, secs - tape_secs + 0.5),
        "--log=" + log_of(a), "--hud=" + a.hud, "--track=%s@%.2f@%.1f" % (p["song"], p["from"], a.db)]


PEAK = -1.0                       # dBTP of what is handed in, at most


def measured(text):
    """What ffmpeg's ebur128=peak=true said: integrated loudness and true peak."""
    import re
    lufs = re.search(r"I:\s+(-?[\d.]+) LUFS", text.split("Summary")[-1])
    tp = re.search(r"True peak:\s*Peak:\s+(-?[\d.]+|-inf) dBFS", text.split("Summary")[-1])
    return {"lufs": float(lufs.group(1)), "tp": float(tp.group(1)) if tp and tp.group(1) != "-inf" else -99.0}


def measure(path, start=0.0, secs=None):
    c = ["ffmpeg", "-hide_banner", "-nostats", "-ss", "%.4f" % start] + (["-t", "%.3f" % secs] if secs else []) + ["-i", path, "-vn", "-af", "ebur128=peak=true", "-f", "null", "-"]
    return measured(subprocess.run(c, capture_output=True, text=True).stderr)


def sound_command(a, cut, secs, gain, out):
    """The sound alone, as the film will have it (encoded: the overshoot is the encoder's)."""
    return ["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.4f" % cut, "-i", raw(a), "-t", "%.3f" % secs, "-vn", "-af", "volume=%.2fdB,afade=t=out:st=%.3f:d=1.5" % (gain, secs - 1.5), "-c:a", "aac", "-b:a", "256k", out]


COLOURS = ["-color_range", "tv", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709"]


def picture(a):
    """The filter: from the full range and the coefficients of 601 (what the game's filmer writes) to limited range and 709, at the size that is asked for."""
    size = "iw:ih" if a.size == "1920x1080" else a.size.replace("x", ":")
    return "scale=%s:in_range=full:out_range=limited:in_color_matrix=bt601:out_color_matrix=bt709:flags=accurate_rnd+full_chroma_int" % size


STEP = 0.15                       # dB of one try of the whole being quieter


def loudest(measured_at, most=20):
    """(gain, what was measured there, all tries): the loudest, in steps down from 0, that has its true peak at PEAK at most."""
    tries = []
    for i in range(most):
        g = -STEP * i
        m = measured_at(g)
        tries.append({"gain": round(g, 2), "lufs": m["lufs"], "tp": m["tp"]})
        if m["tp"] <= PEAK:
            return round(g, 2), m, tries
    return round(g, 2), m, tries


def encode_commands(a, cut, secs, gain=0.0):
    """One (by --crf), or two (two passes, when a size is asked for)."""
    if not a.bitrate:
        return [encode_command(a, cut, secs, gain)]
    v = ["-c:v", "libx264", "-preset", "slow", "-b:v", a.bitrate, "-maxrate", a.maxrate or "30M", "-bufsize", "60M", "-pix_fmt", "yuv420p", "-passlogfile", os.path.splitext(os.path.abspath(a.out))[0] + "_2pass"]
    head = ["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.4f" % cut, "-i", raw(a), "-t", "%.3f" % secs]
    size = ["-vf", picture(a)]
    return [head + ["-an"] + size + v + COLOURS + ["-pass", "1", "-f", "null", "/dev/null"],
            head + ["-af", "volume=%.2fdB,afade=t=out:st=%.3f:d=1.5" % (gain, secs - 1.5)] + size + v + COLOURS + ["-pass", "2", "-movflags", "+faststart", "-c:a", "aac", "-b:a", "256k", os.path.abspath(a.out)]]


def encode_command(a, cut, secs, gain=0.0):
    rate = ["-maxrate", a.maxrate, "-bufsize", "%dM" % (2 * int(a.maxrate.rstrip("M")))] if a.maxrate else []
    return ["ffmpeg", "-y", "-loglevel", "error", "-ss", "%.4f" % cut, "-i", raw(a), "-t", "%.3f" % secs, "-af", "volume=%.2fdB,afade=t=out:st=%.3f:d=1.5" % (gain, secs - 1.5), "-vf", picture(a), "-c:v", "libx264", "-preset", "slow",
            "-crf", str(a.crf)] + rate + COLOURS + ["-pix_fmt", "yuv420p", "-movflags", "+faststart", "-c:a", "aac", "-b:a", "256k", os.path.abspath(a.out)]


def lead_of(events):
    """How far into what was drawn the run begins (s): the game's log has the picture and the second of the run of everything that happens."""
    first = sorted(e["frame"] - e["t"] * 60.0 for e in events[:40])
    return max(0.0, first[len(first) // 2] / 60.0)


def main():
    a = parse()
    d = json.load(open(a.tape))
    p = plan(d, a.song, a.land)
    secs = a.secs or max(p["lands"] + 3.0, d["seconds"] + 1.5)
    print("%s from %.2f s; its last blow when %s lands at %.2f s; %.1f s of film" % (p["song"], p["from"], p["trick"], p["lands"], secs))
    if d["at"].get("name", "") == "Headworks":
        print("(drawn from the tape's own start. A player whose profile is new begins his first run from Headworks half a metre nearer to the Weighbridge, on purpose: main.gd NEARER)")
    if a.dry:
        return 0
    if p["from"] < 0:
        raise SystemExit("one_run: the song is too short for that")
    if a.part in ("both", "draw"):
        env = dict(os.environ)
        if a.game:
            env["PLAY_GAME"] = os.path.abspath(a.game)
        how = subprocess.run([sys.executable, os.path.join(ROOT, "tools/play.py"), "how", "--embedded"] + (["--app", os.path.abspath(a.app)] if a.app else []), env=env, capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout.splitlines()
        if not how:
            raise SystemExit("one_run: play.py does not say how to start it")
        os.makedirs(os.path.dirname(raw(a)), exist_ok=True)
        r = subprocess.run(draw_command(a, p, secs, len(d["tape"]) * 3 / 4 / 360.0, how), env=env, stdin=subprocess.DEVNULL)
        if r.returncode or not os.path.exists(raw(a)):
            return 1
    if a.part in ("both", "encode"):
        cut = lead_of(json.load(open(log_of(a)))["events"])
        # (the song began with the program, that is LEAD s before the run: plan() has reckoned with that)
        print("the run begins %.3f s into what was drawn" % cut)
        # how loud: the sound alone is encoded, measured, and changed as a whole until its true peak is PEAK at most
        probe = os.path.splitext(os.path.abspath(a.out))[0] + "_sound.m4a"

        def at(g):
            subprocess.run(sound_command(a, cut, secs, g, probe), check=True)
            return measure(probe)
        gain, m, said = loudest(at)
        os.remove(probe)
        for c in encode_commands(a, cut, secs, gain):
            subprocess.run(c, check=True)
        m = measure(a.out)
        said.append({"film": True, "gain": round(gain, 2), "lufs": m["lufs"], "tp": m["tp"]})
        if not a.keep_raw:
            os.remove(raw(a))
        print(json.dumps({"out": a.out, "cut": round(cut, 3), "secs": secs, "song_from": p["from"], "song_late_by": round(cut - LEAD, 3), "bytes": os.path.getsize(a.out), "sound": said}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
