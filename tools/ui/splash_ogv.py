"""The splash's film out of its pictures (splash_film.py): Theora, what the engine itself plays, without sound.

  .venv/bin/python tools/ui/splash_ogv.py PICTURES_DIR OUT.ogv [--quality 7]         (the encoder is the one that imageio-ffmpeg brings: Homebrew's has none)"""
import pathlib
import subprocess
import sys

import imageio_ffmpeg


def main():
    a = sys.argv[1:]
    pics, out = pathlib.Path(a[0]).resolve(), pathlib.Path(a[1]).resolve()
    q = a[a.index("--quality") + 1] if "--quality" in a else "7"
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-y", "-framerate", "60", "-i", str(pics / "f_%03d.jpg"), "-c:v", "libtheora", "-q:v", q, "-g", "30", "-pix_fmt", "yuv420p", "-an", str(out)], check=True)
    print("%s: %d pictures, %.1f MB" % (out.name, len(list(pics.glob("f_*.jpg"))), out.stat().st_size / 1e6))


main()
