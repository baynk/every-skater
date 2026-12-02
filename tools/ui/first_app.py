"""The very first start of a packed game on a Mac that has never seen it: how long the loading takes and what still has to be made.

  .venv/bin/python tools/ui/first_app.py PACK.pck OUT.json [--work DIR] [--home DIR] [--name NAME] [--env KEY=VALUE]

--home: a home that is kept, with what the engine has made in it; --name: a name that is kept, with what Metal has made under it. Without them
both are new, and gone afterwards. --env: what the engine finds in its environment (GODOT_MTL_SHADER_LOAD_STRATEGY=lazy: a shader is given to
Metal when the first pipeline wants it, and not all variants of it as soon as it is there).

The engine is run as a copy under a name the system has never seen (what Metal has made is kept under the name of the program: with a name
that is known half of the work is already done), and with a home of its own (what the engine has made is kept there). The packed game is made by
  godot --headless --path GAME --export-pack Mac PACK.pck                                (its shaders as they are)
  godot --embedded -d --ignore-error-breaks --audio-driver Dummy --path GAME --export-pack Mac PACK.pck      (shader_baker/enabled=true: baked)
Times go by how busy the Mac is (the load stands beside them); how much is made does not.
"""
import glob
import json
import os
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENGINE = "/Applications/Godot.app"


def main():
    args = sys.argv[1:]
    work = os.path.join(ROOT, "work/ui/bake")
    if "--work" in args:
        i = args.index("--work")
        work = args[i + 1]
        del args[i:i + 2]
    own = {}
    for k in ("home", "name", "env"):
        if "--" + k in args:
            i = args.index("--" + k)
            own[k] = args[i + 1]
            del args[i:i + 2]
    pack, out = os.path.abspath(args[0]), os.path.abspath(args[1])
    os.makedirs(work, exist_ok=True)
    app = os.path.join(work, "First.app")
    if not os.path.exists(app):
        subprocess.run(["cp", "-cR", ENGINE, app], check=True)
    name = "org.tailrace.first%s" % own.get("name", int(time.time()))
    subprocess.run(["plutil", "-replace", "CFBundleIdentifier", "-string", name, app + "/Contents/Info.plist"], check=True)
    subprocess.run(["codesign", "--force", "--sign", "-", app], check=True, capture_output=True)
    home = os.path.join(work, "home_" + own.get("home", name))
    if "home" not in own:
        shutil.rmtree(home, ignore_errors=True)
    os.makedirs(home, exist_ok=True)
    had = [len([p for p in glob.glob(home + "/**/*", recursive=True) if "shader_cache" in p and os.path.isfile(p)])]
    log = os.path.join(work, name + ".log")
    load = os.getloadavg()[0]
    began = time.time()
    with open(log, "w") as f:
        r = subprocess.run([sys.executable, os.path.join(ROOT, "tools/gpu.py"), "run", "--what", "screens: first start of a pack", "--wait", "1500", "--",
                            "timeout", "300", app + "/Contents/MacOS/Godot", "--embedded", "-d", "--ignore-error-breaks", "--audio-driver", "Dummy", "--resolution", "1280x720",
                            "--main-pack", pack, "-s", os.path.join(ROOT, "tools/ui/boot_pictures.gd"), "--", "--out=" + out + ".pictures.json", "--nosave"],
                           stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, env=dict(os.environ, HOME=home, **dict([own["env"].split("=", 1)] if "env" in own else [])))
    rows = json.load(open(out + ".pictures.json"))
    boot = [p for p in rows if p["mode"] == "boot"]
    cache = [p for p in glob.glob(home + "/**/*", recursive=True) if "shader_cache" in p and os.path.isfile(p)]
    metal = subprocess.run(["getconf", "DARWIN_USER_CACHE_DIR"], capture_output=True, text=True).stdout.strip() + name
    size = sum(os.path.getsize(p) for p in glob.glob(metal + "/**/*", recursive=True) if os.path.isfile(p))
    row = {"pack": os.path.relpath(pack, ROOT), "home": own.get("home", "new"), "name": own.get("name", "new"), "env": own.get("env", ""), "engine_had_files": had[0], "bytes": os.path.getsize(pack), "code": r.returncode, "loading_ms": sum(p["ms"] for p in boot), "longest_ms": max(p["ms"] for p in boot),
           "pictures": len(boot), "pipelines": sum(p["made"] for p in boot), "engine_made_files": len(cache), "engine_made_bytes": sum(os.path.getsize(p) for p in cache),
           "metal_made_bytes": size, "load": [round(load, 1), round(os.getloadavg()[0], 1)], "whole_s": round(time.time() - began, 1)}
    json.dump(row, open(out, "w"), indent=1)
    os.remove(out + ".pictures.json")
    # (what this run has made goes with it)
    if "home" not in own:
        shutil.rmtree(home, ignore_errors=True)
    if "name" not in own and os.path.basename(metal).startswith("org.tailrace.first"):
        shutil.rmtree(metal, ignore_errors=True)
    print(json.dumps(row))


if __name__ == "__main__":
    main()
