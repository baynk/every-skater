#!/usr/bin/env python3
"""Fetch a lean, permissively licensed motion-capture selection. No account.

  .venv/bin/python -I tools/char/fetch_mocap.py [cmu|koeln|rocketbox|accad|100style|all]

CMU (free to use, not to resell as data), TH Koeln (CC BY 4.0), Microsoft
Rocketbox (MIT), OSU ACCAD (CC BY 3.0), 100STYLE (CC BY 4.0, members pulled out of
the remote zip with HTTP range requests).
"""
import io, os, ssl, struct, sys, time, urllib.parse, urllib.request, zipfile, zlib
import certifi
CTX = ssl.create_default_context(cafile=certifi.where())
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets_src/mocap")
UA = {"User-Agent": "asset-fetch/1.0"}


def get(u, headers=None, t=180):
    for a in range(5):
        try:
            return urllib.request.urlopen(urllib.request.Request(u, headers={**UA, **(headers or {})}), timeout=t, context=CTX).read()
        except Exception as e:
            print("retry", u, e, flush=True); time.sleep(3 * (a + 1))
    raise SystemExit("failed " + u)


def save(u, p):
    if os.path.exists(p) and os.path.getsize(p) > 100:
        return
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, "wb").write(get(u)); print("got", os.path.relpath(p, ROOT), os.path.getsize(p), flush=True)


CMU = """140_01 140_02 140_03 140_04 140_06 140_07 140_08 140_09 139_02 139_01 139_09 139_16 139_17 139_18 139_29
77_16 77_17 77_18 90_12 90_13 90_16 90_17 90_18 90_01 85_15 85_07 104_13 91_59 143_01 143_02 143_03 143_05 143_06 143_08 143_18 143_29
141_04 141_06 141_08 141_20 141_27 13_11 13_39 02_04 49_18 49_19 90_24 90_25 89_06 136_10 136_13 77_14 16_01 16_03 118_01 118_10 75_08 75_06 75_15 82_05 137_28 142_04 91_12 91_23 132_23 16_35 09_01""".split()
KOELN = """Take_2015-11-25_03.00.43_PM_falling Take_2015-11-25_03.02.43_PM_getsShot Take_2015-11-25_03.07.43_PM_superman
Take_2014-12-16_10.20.06_AM Take_2014-12-16_03.16.30_PM Take_2016-01-06_11.21.20_AM Take_2016-01-05_03.43.20_PM Take2017-01-11_11.37.22AM
Take2017-01-11_11.31.54AM Take_2016-01-06_12.20.20_AM Take_2016-01-06_10.22.20_AM Take_2014-12-16_10.23.53_AM Take2018-01-17_10.49.04AM Take2017-01-11_02.30.59PM
Take2017-01-11_02.34.54PM Take_2019-01-09_G3_Cafe_02 Take_2019-01-08_hindernis2 Take_2019-01-09_G5_Sprung Take_2019-01-09_G5_Sprung2 Take_2019-01-09_G5_froehlich
Take_2014-12-16_11.16.46_AM Take_2014-12-16_03.27.48_PM Take_2014-12-16_11.35.19_AM Take_2014-12-16_10.19.43_AM Take_2019-01-09_E_Nussknacker1 Take_2019-01-09_G4_tod
Take_2019-01-09_G7_Verzweiflung Take_2019-01-08_G2_Aerger Langsames_Gehen Take2018-01-17_12.13.12AM""".split()
RB = """m_cheer_01 m_cheer_02 m_cheer_03 m_claphands_01 m_claphands_02 m_cell_phone_textmessage m_cell_phone_listen_01 m_cell_phone_talk_01 m_crouch_idle m_crouch_in m_crouch_out m_crouch_gestic
m_idle_neutral_01 m_idle_neutral_03 m_idle_neutral_04 m_idle_breathe_01 m_idle_look_around_01 m_idle_look_around_03 m_idle_waiting_01 m_idle_stretch_arms_01 m_idle_shake_leg_01 m_idle_scratch_head_01
m_sit_table_idle_neutral_01 m_sit_table_idle_relaxed_01 m_sit_table_idle_look_around m_sit_table_gestic_thoughtful m_sit_chair_idle_relaxed_01 m_sit_down_table_left m_sit_stand_up_table_left
m_take_picture m_drink_drinking m_drink_idle m_headphones_idle m_gestic_laugh_loud m_gestic_talk_cool m_gestic_listen_neutral_01 m_gestic_shrug_01 m_walk_cool_01 m_walk_neutral_01 m_walk_bruised m_run_neutral m_run_stop m_run_injured m_wave_01""".split()
STYLE = ["Neutral_ID", "Neutral_FW", "Neutral_FR", "Neutral_TR1", "Crouched_ID", "Crouched_FW", "Balance_ID", "Balance_FW", "Balance_FR", "ArmsOut", "Drunk_FW", "Drunk_FR", "Drunk_ID", "Skip_FW",
         "LimpLeft_FW", "Swimming", "Teapot", "HandsInPockets_ID", "HandsInPockets_FW", "ArmsFolded_ID", "Angry_ID", "Rushed_FR", "Relaxed", "Waiting", "WideLegs_ID", "WideLegs_FW", "BigSteps_FR", "Cool", "OnPhoneLeft_ID", "OnPhoneLeft_FW", "Swat_ID", "Rocket_FR", "LeanBack_ID", "Elated_FW", "Elated_ID", "Proud_ID", "Superman_FR", "Phone"]


def cmu():
    tree = {}
    import json
    for t in json.loads(get("https://api.github.com/repos/una-dinosauria/cmu-mocap/git/trees/master?recursive=1"))["tree"]:
        if t["path"].endswith(".bvh"):
            tree[os.path.basename(t["path"])[:-4]] = t["path"]
    for n in CMU:
        if n not in tree:
            print("missing", n); continue
        save("https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/" + tree[n], f"{OUT}/cmu_bvh/{n}.bvh")


def koeln():
    for n in KOELN:
        save("https://mocap.web.th-koeln.de/mocap_data/" + urllib.parse.quote(n + ".bvh"), f"{OUT}/koeln_bvh/{n}.bvh")


def rocketbox():
    import json
    tree = {os.path.basename(t["path"])[:-8]: t["path"] for t in json.loads(get("https://api.github.com/repos/microsoft/Microsoft-Rocketbox/git/trees/master?recursive=1"))["tree"]
            if t["path"].startswith("Assets/Animations") and t["path"].endswith(".max.fbx")}
    for n in RB:
        if n not in tree:
            print("missing", n); continue
        save("https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/master/" + tree[n], f"{OUT}/rocketbox_fbx/{n}.fbx")


def accad():
    for z in ("Female1_bvh.zip", "Male1_bvh.zip", "Male2_bvh.zip"):
        save("https://accad.osu.edu/sites/accad.osu.edu/files/" + z, f"{OUT}/accad_zip/{z}")


class Remote(io.RawIOBase):
    def __init__(self, url):
        self.u = url; self.pos = 0
        r = urllib.request.urlopen(urllib.request.Request(url, headers={**UA, "Range": "bytes=0-0"}), timeout=120, context=CTX)
        self.n = int(r.headers["Content-Range"].split("/")[1])
    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.pos
    def seek(self, o, w=0):
        self.pos = o if w == 0 else self.pos + o if w == 1 else self.n + o
        return self.pos
    def read(self, k=-1):
        if k < 0: k = self.n - self.pos
        if k == 0 or self.pos >= self.n: return b""
        b = get(self.u, {"Range": f"bytes={self.pos}-{min(self.n, self.pos + k) - 1}"})
        self.pos += len(b); return b
    def readinto(self, b):
        d = self.read(len(b)); b[:len(d)] = d; return len(d)


def style():
    z = zipfile.ZipFile(io.BufferedReader(Remote("https://zenodo.org/records/8127870/files/100STYLE.zip?download=1"), 1 << 20))
    names = [i for i in z.infolist() if i.filename.lower().endswith((".bvh", ".csv", ".txt", ".md"))]
    os.makedirs(f"{OUT}/100style_bvh", exist_ok=True)
    open(f"{OUT}/100style_bvh/_index.txt", "w").write("\n".join(f"{i.filename}\t{i.file_size}" for i in z.infolist()))
    for i in names:
        b = os.path.basename(i.filename)
        if not i.filename.lower().endswith(".bvh") or any(b.startswith(s) for s in STYLE):
            p = f"{OUT}/100style_bvh/{b}"
            if not os.path.exists(p):
                open(p, "wb").write(z.read(i)); print("got", b, i.file_size, flush=True)


what = sys.argv[1] if len(sys.argv) > 1 else "all"
for k, f in (("cmu", cmu), ("koeln", koeln), ("rocketbox", rocketbox), ("accad", accad), ("100style", style)):
    if what in (k, "all"):
        try:
            f()
        except BaseException as e:
            print("ERR", k, e, flush=True)
