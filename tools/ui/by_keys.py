"""What a lesson says, done with the keys of the keyboard in the game itself, as a person does it (not to the picture): how often it comes.

  .venv/bin/python tools/ui/by_keys.py COPY OUT.txt [--n 10] [--port 7953] [--seed 1] [--what 360,wall,lip]

Drawn without a window (play.py), practice, a new profile. Each try: put somewhere, rolled, the keys pressed with hands that differ a little; what the game says it was (--log)."""
import argparse
import json
import math
import os
import random
import signal
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# flat ground with room: x, y, z, degrees
FLAT = [(-33.99, 5.0, -36.5, 90.0), (17.01, 2.4, -42.5, 180.0)]


def main():
    a = argparse.ArgumentParser()
    a.add_argument("copy")
    a.add_argument("out")
    a.add_argument("--n", type=int, default=10)
    a.add_argument("--port", type=int, default=7953)
    a.add_argument("--seed", type=int, default=1)
    a.add_argument("--what", default="360,wall")
    # x,y,z,nx,nz of a wall's face on its floor (tests/lesson_try.gd faces)
    a.add_argument("--wall", default="-24.03,5.0,-39.9,0,1;-23.67,5.0,-40.35,0,-1;55.55,5.0,-52.2,0,1;44.0,2.6,-6.3,1,0")
    a.add_argument("--kerb", default="-10.5,5.0,-33.4,0,1;-12.5,5.0,-37.4,0,-1;11.2,-0.6,4.3,0,1;64.0,3.2,30.5,0,1")
    a.add_argument("--lip", default="")       # x,y,z,nx,nz of the foot of a ramp: n out of it
    o = a.parse_args()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    os.environ["PLAY_GAME"] = os.path.abspath(o.copy)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import play
    log = os.path.abspath(o.out) + ".log.json"
    rng = random.Random(o.seed)
    play.PORT = o.port
    g = play.launch(["--godot", "--embedded", "--scene", "res://src/main.tscn", "--state", "--nosave", "--size", "640x360", "--port", str(o.port), "--drive_idle=600", "--log=" + log])
    out = open(o.out, "w")

    def say(s):
        print(s, flush=True)
        out.write(s + "\n")
        out.flush()

    def state():
        return g.cmd(cmd="state")["state"]

    def call(m, *args):
        return g.cmd(cmd="call", method=m, args=list(args))

    def events():
        call("_write_log")
        try:
            return json.load(open(log))["events"]
        except (OSError, ValueError):
            return []

    def put(x, y, z, deg, v):
        for k in ("space", "l", "e", "q", "w", "j", "k"):
            g.key(k, False)
        call("test_place", x, y, z, deg, v)
        g.step(6)

    try:
        n = 0
        while state()["mode"] != "title" and n < 20000:
            g.step(20)
            n += 20
        call("go", "practice")
        g.step(60)
        for what in o.what.split(","):
            came = 0
            rows = []
            for i in range(o.n):
                seen = len(events())
                if what == "360":
                    x, y, z, deg = FLAT[i % len(FLAT)]
                    put(x, y, z, deg, rng.uniform(3.5, 5.5))
                    first, second = rng.choice([("space", "e"), ("space", "q")]), rng.randint(0, 6)
                    turn = first[1]
                    g.key("space", True)
                    g.step(second)
                    g.key(turn, True)
                    g.step(rng.randint(24, 40))
                    g.key("space", False)
                    for k in range(60):
                        g.step(3)
                        if any(e["e"] in ("land", "bail") for e in events()[seen:]):
                            break
                    g.key(turn, False)
                    ev = events()[seen:]
                    land = [e for e in ev if e["e"] == "land"]
                    bail = [e for e in ev if e["e"] == "bail"]
                    deg_ = abs(land[0].get("spin", 0.0)) if land else 0.0
                    ok = bool(land) and not bail and deg_ >= 300.0
                    rows.append("%s %.0f degrees%s" % (turn.upper(), deg_, " fell" if bail else ""))
                elif what == "wall":
                    walls = o.wall.split(";")
                    x, y, z, nx, nz = [float(q) for q in walls[(i // 2) % len(walls)].split(",")]
                    side = -1.0 if i % 2 else 1.0
                    tx, tz = -nz * side, nx * side
                    slant = math.radians(rng.uniform(20.0, 38.0))
                    v = rng.uniform(4.0, 6.0)
                    dx, dz = tx * math.cos(slant) - nx * math.sin(slant), tz * math.cos(slant) - nz * math.sin(slant)
                    back = v * 1.1
                    px, pz = x - dx * back + nx * 0.3, z - dz * back + nz * 0.3
                    put(px, y, pz, math.degrees(math.atan2(dx, -dz)), v)
                    g.step(rng.randint(10, 30))
                    g.key("l", True)
                    for k in range(40):
                        g.step(3)
                        if any(e["e"] in ("wall", "bail") for e in events()[seen:]):
                            break
                    g.step(10)
                    g.key("l", False)
                    ev = events()[seen:]
                    ok = any(e["e"] == "wall" for e in ev)
                    rows.append("wall %d %.0f degrees %.1f m/s %s" % ((i // 2) % len(walls), math.degrees(slant), v, "rode" if ok else ",".join(e["e"] for e in ev if e["e"] in ("bail", "stumble", "brush", "manual", "missed"))))
                elif what == "kerb":
                    kerbs = o.kerb.split(";")
                    x, y, z, nx, nz = [float(q) for q in kerbs[i % len(kerbs)].split(",")]
                    a_ = math.radians(rng.uniform(-40.0, 40.0))
                    v = rng.uniform(3.0, 5.0)
                    dx, dz = -nx * math.cos(a_) + nz * math.sin(a_), -nz * math.cos(a_) - nx * math.sin(a_)
                    put(x - dx * v * 1.0, y, z - dz * v * 1.0, math.degrees(math.atan2(dx, -dz)), v)
                    g.step(rng.randint(4, 24))
                    g.key("space", True)
                    for k in range(30):
                        g.step(3)
                        if any(e["e"] in ("hop", "bail", "stumble") for e in events()[seen:]):
                            break
                    g.step(6)
                    g.key("space", False)
                    ev = events()[seen:]
                    ok = any(e["e"] == "hop" for e in ev)
                    rows.append("kerb %d %.0f degrees %.1f m/s %s" % (i % len(kerbs), math.degrees(a_), v, "up" if ok else ",".join(e["e"] for e in ev if e["e"] in ("bail", "stumble", "brush", "pop", "lock"))))
                else:
                    x, y, z, nx, nz = [float(q) for q in o.lip.split(",")]
                    back = rng.uniform(8.0, 11.0)
                    put(x + nx * back, y, z + nz * back, math.degrees(math.atan2(-nx, nz)), rng.uniform(3.5, 5.0))
                    g.key("w", True)
                    for k in range(80):
                        g.step(3)
                        s = state()
                        if math.hypot(s["pos"][0] - x, s["pos"][2] - z) < 0.8 or s["pos"][1] > y + 0.4:
                            break
                    g.key("w", False)
                    g.step(rng.randint(2, 12))
                    g.key("l", True)
                    for k in range(50):
                        g.step(3)
                        if any(e["e"] in ("lock", "bail") for e in events()[seen:]) or state()["state"] == "grind":
                            break
                    g.step(20)
                    ok = state()["state"] == "grind"
                    g.key("l", False)
                    ev = events()[seen:]
                    rows.append("%s" % ("stands" if ok else ",".join("%s %s" % (e["e"], e.get("why", "")) for e in ev if e["e"] in ("bail", "missed", "lock", "air"))))
                came += int(ok)
                g.step(40)
            say("%s: %d of %d" % (what, came, o.n))
            for r in rows:
                say("   " + r)
    finally:
        try:
            g.s.settimeout(5)
            g.cmd(cmd="quit")
        except BaseException:
            pass
        try:
            g.proc.wait(8)
        except BaseException:
            g.proc.kill()
        out.close()


main()
