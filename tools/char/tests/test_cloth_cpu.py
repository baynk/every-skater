#!/usr/bin/env python3
"""Do the bunches, by which the cloth's kernels look for the nearest place of the other garment, find what looking at every place finds? The cloth of
two moves is worked out on the processor (tools/char/cloth_cpu) with the kernels as they are and with the search written out: no point may differ.

  .venv/bin/python -I tools/char/tests/test_cloth_cpu.py [GAME_DIR] [--only "NAME;NAME;"]"""
import json, os, re, struct, subprocess, sys, tempfile
import numpy as np
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")); sys.path.insert(0, os.path.join(ROOT, "tools/char/cloth_cpu"))
import kernels as K
a = sys.argv[1:]; only = a[a.index("--only") + 1] if "--only" in a else "360 left;hardflip;"; game = os.path.abspath(next((x for x in a if x[0] != "-" and x != only), os.path.join(ROOT, "game")))
EVERY = """int place(vec3 p, vec3 n, uint bunch, float same) {
	float best = 0.0090;
	int k = -1;
	for (uint l = bunch == 0u ? 0u : LEAD_S; l < (bunch == 0u ? LEAD_S : LEAD_S + LEAD_T); l++) {
		uint j = idx[A_LD + l];
		vec3 e = p - AT(j);
		float d2 = dot(e, e);
		if (d2 < best && dot(n, OF(j)) > same) {
			best = d2;
			k = int(l);
		}
	}
	return k;
}
"""
with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR")) as d:
    fr = os.path.join(d, "frames.bin")
    subprocess.check_call(["godot", "--headless", "--fixed-fps", "60", "--path", game, "-s", "res://tests/cloth_frames.gd", "--", "--part", "moves", "--every", "2", "--only", only, "--out", fr], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    src = open(os.path.join(game, "src/anim/cloth_kernels.gd")).read(); i = src.index("int place(vec3 p"); j = src.index("bool sheet(vec3 p"); out = []
    for nm, text in (("as it is", src), ("every place", src[:i] + EVERY + src[j:])):
        gd = os.path.join(d, "k.gd"); open(gd, "w").write(text); o = os.path.join(d, nm.split()[0])
        subprocess.check_call([sys.executable, "-I", os.path.join(ROOT, "tools/char/cloth_cpu/kernels.py"), game, "--kernels", gd, "--frames", fr, "--out", o], stdout=subprocess.DEVNULL)
        subprocess.check_call([o + "/cloth_cpu", o + "/cloth.bin", fr, o + "/x.bin", "--what", "dumpx"], stdout=subprocess.DEVNULL)
        b = open(o + "/x.bin", "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); out.append(np.frombuffer(b.read(), "<f4").reshape(h["frames"], -1, 4))
    e = np.abs(out[0] - out[1]); ok = e.max() == 0.0 and len(out[0]) > 20 and np.isfinite(out[0]).all()
    # and is a difference seen at all? (the search left out altogether)
    gd = os.path.join(d, "k.gd"); open(gd, "w").write(src[:i] + "int place(vec3 p, vec3 n, uint bunch, float same) { return -1; }\n" + src[j:]); o = os.path.join(d, "none")
    subprocess.check_call([sys.executable, "-I", os.path.join(ROOT, "tools/char/cloth_cpu/kernels.py"), game, "--kernels", gd, "--frames", fr, "--out", o], stdout=subprocess.DEVNULL)
    subprocess.check_call([o + "/cloth_cpu", o + "/cloth.bin", fr, o + "/x.bin", "--what", "dumpx"], stdout=subprocess.DEVNULL)
    b = open(o + "/x.bin", "rb"); n = struct.unpack("<I", b.read(4))[0]; h = json.loads(b.read(n)); e2 = np.abs(out[0] - np.frombuffer(b.read(), "<f4").reshape(h["frames"], -1, 4))[:, :, :3]
    print("%d frames, %d points: most difference %.6f mm (the test sees a difference: without any search it is %.1f mm): %s" % (len(out[0]), out[0].shape[1], e[:, :, :3].max() * 1000, e2.max() * 1000, "ok" if ok and e2.max() > .005 else "FAIL"))
    sys.exit(not (ok and e2.max() > .005))
