#!/usr/bin/env python3
"""The picture that stands behind the title on a first start: taken (still.gd), looked at, put away for the game.
  tools/heavy.py run --short --what "screens: pictures of the place" -- python3 tools/ui/still.py take OUT [--views ABS.json] [--size 1280x800] [--game DIR]
  .venv/bin/python tools/ui/still.py sheet OUT SHEET.jpg
  python3 tools/ui/still.py pack PICTURE.png [--q 0.86]       -> game/src/ui/still.res (a lossy WebP in a resource: no import, about a megabyte)"""
import glob
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def opt(a, k, d):
    return a[a.index(k) + 1] if k in a else d


def main():
    a = sys.argv[1:]
    if a[0] == "take":
        cmd = ["godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--path", opt(a, "--game", os.path.join(ROOT, "game")), "--resolution", opt(a, "--size", "1280x800"),
               "-s", os.path.join(ROOT, "tools/ui/still.gd"), "--", "--out=" + os.path.abspath(a[1])]
        if "--views" in a:
            cmd.append("--views=" + opt(a, "--views", ""))
        sys.exit(subprocess.run([sys.executable, os.path.join(ROOT, "tools/gpu.py"), "run", "--wait", "400", "--what", "screens: pictures of the place", "--", "timeout", "140"] + cmd,
                                stdin=subprocess.DEVNULL).returncode)
    if a[0] == "sheet":
        from PIL import Image, ImageDraw
        fs = sorted(glob.glob(a[1] + "/*.png"))
        w = 640
        ims = [Image.open(f).convert("RGB") for f in fs]
        h = int(w * ims[0].height / ims[0].width)
        s = Image.new("RGB", (w * 3, h * ((len(ims) + 2) // 3)))
        for i, m in enumerate(ims):
            m = m.resize((w, h), Image.LANCZOS)
            ImageDraw.Draw(m).text((10, 8), os.path.basename(fs[i])[:-4], fill=(255, 255, 255))
            s.paste(m, ((i % 3) * w, (i // 3) * h))
        s.save(a[2], quality=88)
    if a[0] == "pack":
        gd = os.path.join(ROOT, "work/screens2/still_pack.gd")
        os.makedirs(os.path.dirname(gd), exist_ok=True)
        with open(gd, "w") as f:
            f.write("""extends SceneTree
func _initialize() -> void:
	var im := Image.load_from_file("%s")
	im.convert(Image.FORMAT_RGB8)
	var t := PortableCompressedTexture2D.new()
	t.keep_compressed_buffer = true
	t.create_from_image(im, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, %s)
	print(ResourceSaver.save(t, "%s"), " ", t.get_size())
	quit()
""" % (os.path.abspath(a[1]), opt(a, "--q", "0.86"), os.path.join(ROOT, "game/src/ui/still.res")))
        subprocess.run(["godot", "--headless", "--path", os.path.join(ROOT, "game"), "-s", gd], stdin=subprocess.DEVNULL, timeout=60)


main()
