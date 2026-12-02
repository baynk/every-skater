"""Cached frames and per-segment working files in work/track/seg/<name>/.

A segment's pictures come from a film (frame numbers), from an interlaced film taken apart into fields (`fields`: two pictures a frame,
numbered 2 * frame and 2 * frame + 1), or from a directory of numbered photographs (`photos`)."""
import json
import os
import subprocess
import cv2
import numpy as np
import lens
from video import Video, ROOT
from segs import SEGS

CLIPS = os.path.join(ROOT, "refs", "clips")
WORK = os.path.join(ROOT, "work", "track", "seg")
OUT = os.path.join(ROOT, "research", "track")


SHARED = {"fused.npz", "cam.json", "box.json", "board.json", "det.json", "track.json", "pose_raw.npz", "masks.npz", "f"}


def base(name):
    """A segment may share another's frames and key points: SEGS[name]['alias']."""
    return SEGS.get(name, {}).get("alias", name)


def d(name, *p):
    if p and p[0] in SHARED:
        name = base(name)
    q = os.path.join(WORK, name, *p)
    os.makedirs(os.path.dirname(q) if "." in os.path.basename(q) else q, exist_ok=True)
    return q


def video(name):
    return Video(os.path.join(CLIPS, SEGS[name]["file"]))


def frame_numbers(name):
    s = SEGS[name]
    if "frames" in s:                       # still bursts: an explicit list
        return list(s["frames"])
    return list(range(s["f"][0], s["f"][1] + 1, s.get("step", 1)))


def pictures(name, a, b):
    """(number, image) for the segment's pictures numbered a to b, before any cropping."""
    s = SEGS[name]
    if s.get("photos"):
        for n in range(a, b + 1):
            im = cv2.imread(os.path.join(CLIPS, s["file"], f"{n:05d}.jpg"))
            if im is not None:
                yield n, im
    elif s.get("fields"):
        v = video(name)
        cmd = ["ffmpeg", "-v", "error", "-nostdin", "-threads", "2", "-i", v.path, "-map", "0:v:0", "-vf", f"bwdif=mode=send_field,select='between(n,{a},{b})',scale={v.w}:{v.h}:flags=lanczos",
               "-fps_mode", "passthrough", "-frames:v", str(b - a + 1), "-f", "rawvideo", "-pix_fmt", "bgr24", "-"]
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, bufsize=10 ** 8)
        try:
            for n in range(a, b + 1):
                buf = p.stdout.read(v.w * v.h * 3)
                if len(buf) < v.w * v.h * 3:
                    break
                yield n, np.frombuffer(buf, np.uint8).reshape(v.h, v.w, 3).copy()
        finally:
            p.stdout.close()
            p.wait()
    else:
        yield from video(name).frames(a, b)


def cache_frames(name):
    ns = frame_numbers(name)
    need = [n for n in ns if not os.path.exists(os.path.join(WORK, name, "f", f"{n:06d}.jpg"))]
    if not need:
        return ns
    os.makedirs(os.path.join(WORK, name, "f"), exist_ok=True)
    want = set(need)
    s = SEGS[name]
    for n, im in pictures(name, min(need), max(need)):
        if n in want:
            if "crop" in s:                      # the picture inside a frame with borders: (x0, y0, x1, y1)
                x0, y0, x1, y1 = s["crop"]
                im = im[y0:y1, x0:x1]
            if "fisheye" in s:                   # a very wide lens made straight: (its f, f of the straight picture, (width, height) of it)
                im = lens.straighten(im, *s["fisheye"])
            if "size" in s:                      # (width, height) to work at
                im = cv2.resize(im, s["size"], interpolation=cv2.INTER_AREA)
            cv2.imwrite(os.path.join(WORK, name, "f", f"{n:06d}.jpg"), im, [cv2.IMWRITE_JPEG_QUALITY, 95])
    return ns


def load_frame(name, n):
    p = os.path.join(WORK, base(name), "f", f"{n:06d}.jpg")
    if not os.path.exists(p):                # the cache is thrown away to save disk
        cache_frames(base(name))
    return cv2.imread(p)


def fps(name):
    """Pictures of the segment per real second, before repeats are dropped."""
    s = SEGS[name]
    return s.get("fps") or (2 * video(name).fps if s.get("fields") else video(name).fps / s.get("step", 1))


def film_fps(name):
    """Rate of the numbers n in the film itself (None for photographs): how fast the film runs, not how fast the skater moved."""
    s = SEGS[name]
    return None if s.get("photos") else (2 if s.get("fields") else 1) * video(name).fps


def place(name, n):
    """Where picture n is in its source: seconds into the film, or the number of the photograph."""
    s = SEGS[name]
    if s.get("photos"):
        return dict(photo=int(n))
    v = video(name)
    k = n // 2 if s.get("fields") else n
    return dict(start=round(v.time(int(k)) + (n % 2 / (2 * v.fps) if s.get("fields") else 0.0), 3))


SENSOR_MM = 6.17                             # width of the sensor of the camera the photo bursts were taken with (1/2.3 inch, 4:3)


def focal_px(name, ns):
    """Focal length of each photo ns in pixels, from what the camera wrote into it (kept in source.json)."""
    s = SEGS[name]
    if not s.get("photos"):
        raise KeyError(f"{name} is not made of photographs")
    ph = json.load(open(os.path.join(CLIPS, s["file"], "source.json")))["photos"]
    return np.array([ph[str(int(n))]["focal_mm"] / SENSOR_MM * ph[str(int(n))]["thumb_size"][0] for n in ns])


def slowdown(name):
    """Seconds of film per real second: 1 for film at its true speed, more for photo bursts held on the screen."""
    s = SEGS[name]
    if "frames" in s and len(s["frames"]) > 1 and s.get("fps"):
        return (s["frames"][1] - s["frames"][0]) / video(name).fps * s["fps"]
    return 1.0


def jload(path, default=None):
    return json.load(open(path)) if os.path.exists(path) else default


class NpEnc(json.JSONEncoder):
    def default(self, o):
        if isinstance(o, np.floating):
            return float(o)
        if isinstance(o, np.integer):
            return int(o)
        if isinstance(o, np.ndarray):
            return o.tolist()
        return super().default(o)


def jsave(path, obj, **k):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    json.dump(obj, open(path, "w"), cls=NpEnc, **k)
