"""Frame-accurate video access for the tracking scripts.

Frames are numbered by presentation order from the start of the file. We probe every packet's
pts once (cached beside the results in work/track/pts/), then decode with ffmpeg from a keyframe
at or before the wanted range and pick frames by pts. So a frame number means the same picture in
every script, whatever the container, and non-square pixels are corrected to square.
"""
import json
import os
import subprocess
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CACHE = os.path.join(ROOT, "work", "track", "pts")


def _probe(path):
    os.makedirs(CACHE, exist_ok=True)
    key = os.path.basename(path) + f".{os.path.getsize(path)}.json"
    cp = os.path.join(CACHE, key)
    if os.path.exists(cp):
        info = json.load(open(cp))
        if "rotation" not in info:
            info["rotation"] = _rotation(path)
            json.dump(info, open(cp, "w"))
        return info
    info = json.loads(subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
         "stream=codec_name,width,height,avg_frame_rate,r_frame_rate,sample_aspect_ratio,start_time,time_base",
         "-of", "json", path], capture_output=True, text=True, check=True).stdout)["streams"][0]
    txt = subprocess.run(
        ["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "packet=pts_time,flags",
         "-of", "csv=p=0", path], capture_output=True, text=True, check=True).stdout
    pts, keys = [], []
    for line in txt.splitlines():
        p = line.split(",")
        if len(p) < 2 or p[0] in ("N/A", ""):
            continue
        t = float(p[0])
        if "K" in p[1]:
            keys.append(t)          # still usable as a seek point even when it is discarded
        if "D" in p[1]:
            continue                # before the edit list start: never shown, so not numbered
        pts.append(t)
    info["rotation"] = _rotation(path)
    info["pts"] = sorted(pts)
    info["keys"] = sorted(keys)
    json.dump(info, open(cp, "w"))
    return info


def _rotation(path):
    """Degrees a phone film must be turned to stand upright (ffmpeg turns it when it decodes)."""
    r = json.loads(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream_side_data=rotation", "-of", "json", path],
                                  capture_output=True, text=True, check=True).stdout)
    for st in r.get("streams", []):
        for sd in st.get("side_data_list", []):
            if "rotation" in sd:
                return int(round(float(sd["rotation"])))
    return 0


def _ratio(s, default=1.0):
    try:
        a, b = s.replace(":", "/").split("/")
        return float(a) / float(b) if float(b) else default
    except Exception:
        return default


class Video:
    def __init__(self, path):
        self.path = path
        i = _probe(path)
        self.sar = _ratio(i.get("sample_aspect_ratio") or "1/1") or 1.0
        self.w0, self.h = int(i["width"]), int(i["height"])
        if abs(i.get("rotation", 0)) % 180 == 90:
            self.w0, self.h = self.h, self.w0
        self.w = int(round(self.w0 * self.sar))
        self.pts = np.array(i["pts"])
        self.keys = np.array(i["keys"])
        self.fps = _ratio(i["avg_frame_rate"])
        d = np.diff(self.pts)
        if len(d):
            med = float(np.median(d))
            if med > 0 and abs(1 / med - self.fps) / self.fps > 0.02:
                self.fps = 1 / med
        self.nframes = len(self.pts)
        self.codec = i.get("codec_name", "")

    def time(self, n):
        return float(self.pts[n] - self.pts[0])

    def frames(self, f0, f1, step=1):
        """Yield (frame_number, BGR image) for f0..f1 inclusive."""
        f0, f1 = max(0, f0), min(self.nframes - 1, f1)
        t0 = self.pts[f0]
        prev = self.keys[self.keys <= t0 + 1e-6]
        ks = float(prev[-1]) if len(prev) else float(self.pts[0])
        # seek a little before the keyframe, decode with original timestamps and select by pts
        start_off = float(self.pts[0])
        args = ["ffmpeg", "-v", "error", "-nostdin", "-threads", "2"]
        if self.codec in ("h264", "hevc"):
            args += ["-hwaccel", "videotoolbox"]      # the CPU is shared with other jobs
        # programme streams (mpeg1/2) carry few time stamps and land anywhere after a seek: those are decoded from the beginning
        if f0 > 0 and len(prev) and ks > start_off + 1e-3 and not self.codec.startswith("mpeg"):
            args += ["-ss", f"{max(0.0, ks - 0.001):.6f}", "-copyts"]
        else:
            args += ["-copyts"]
        mid0 = t0 - 0.4 * self._dt(f0)
        mid1 = self.pts[f1] + 0.4 * self._dt(f1)
        vf = f"select='between(t,{mid0:.6f},{mid1:.6f})'"
        if self.sar != 1.0:
            vf += f",scale={self.w}:{self.h}:flags=lanczos"
        args += ["-i", self.path, "-map", "0:v:0", "-vf", vf, "-fps_mode", "passthrough",
                 "-frames:v", str(f1 - f0 + 1), "-f", "rawvideo", "-pix_fmt", "bgr24", "-"]
        p = subprocess.Popen(args, stdout=subprocess.PIPE, bufsize=10 ** 8)
        size = self.w * self.h * 3
        n = f0
        try:
            while n <= f1:
                buf = p.stdout.read(size)
                if len(buf) < size:
                    break
                if (n - f0) % step == 0:
                    yield n, np.frombuffer(buf, np.uint8).reshape(self.h, self.w, 3).copy()
                n += 1
        finally:
            p.stdout.close()
            p.kill()
            p.wait()

    def frame(self, n):
        for k, im in self.frames(n, n):
            return im
        return None

    def _dt(self, n):
        if n + 1 < self.nframes:
            return float(self.pts[n + 1] - self.pts[n]) or 1 / self.fps
        return 1 / self.fps
