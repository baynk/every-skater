"""What players of EA's skate. download to change how it plays: Thunderstore's public ReSkate package list.

    python3 -I research/reskate_mods.py fetch    # -> work/reskate/packages-YYYY-MM-DD.json (not in git)
    python3 -I research/reskate_mods.py table    # -> research/reskate_mods.json + printed table

Downloads are summed over every version, so a mod that updates often counts its users more than once.
Most packages are clothes and ported maps; those are left out. Read the ranking, not the totals.
"""
import glob
import json
import os
import re
import ssl
import sys
import time
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.path.dirname(HERE), "work", "reskate")
OUT = os.path.join(HERE, "reskate_mods.json")
URL = "https://thunderstore.io/c/reskate/api/v1/package/"

GROUPS = {
    "camera": r"\bcam(era)?\b|fisheye|\bfilmer\b|_cam(era)?\b",
    "bail consequences": r"\bwounds?\b|\bblood|\bbruis|\bragdoll|\bhall of meat\b|\bboards? (break|wear)|slams? .{0,20}snap",
    "animation and style": r"animator studio|\bsteez|\bone[- _]foot",
    "landing, balance, trucks": r"\blandings?\b.*\bsketchy|\babsorb|\btruck tightness|\bmanuals? (keep|roll)|\bphysics trainer",
    "surface and board sound": r"surface sounds?|wheel sounds?|\bsfx\b",
    "music": r"soundtrack|\bsongs?\b|\btracks\b|radio station|playlist",
    "HUD": r"\bhud\b|speedometer",
    "light and colour": r"colou?r correction|true darkness|make nights|lit nights|\bshader|overcast|weather",
}
COMPILED = {g: re.compile(p, re.I) for g, p in GROUPS.items()}
CLOTHES = re.compile(r"\b(jeans?|hoodie|pants|tee|tees|shirt|jacket|shorts|shoes?|sneakers?|beanie|costumes?|decks?|boards? for)\b", re.I)


def groups(p):
    d = p["versions"][0]["description"]
    text = p["full_name"].replace("_", " ") + " " + d
    if CLOTHES.search(text) and "Cosmetics" in (p.get("categories") or []) and not re.search(r"\bwounds?\b|boards? wear|snap your board", text, re.I):
        return set()
    return {g for g, rx in COMPILED.items() if rx.search(text)}


def table(packages):
    out = {g: [] for g in GROUPS}
    for p in packages:
        n = sum(v.get("downloads", 0) for v in p["versions"])
        for g in groups(p):
            out[g].append((n, p["full_name"], p["versions"][0]["description"][:160]))
    for g in out:
        out[g].sort(reverse=True)
    return out


def cmd_fetch():
    os.makedirs(CACHE, exist_ok=True)
    bundle = "/etc/ssl/cert.pem"
    ctx = ssl.create_default_context(cafile=bundle if os.path.exists(bundle) else None)
    req = urllib.request.Request(URL, headers={"User-Agent": "research-script/1.0"})
    with urllib.request.urlopen(req, timeout=120, context=ctx) as r:
        data = r.read()
    path = os.path.join(CACHE, time.strftime("packages-%Y-%m-%d.json"))
    with open(path, "wb") as f:
        f.write(data)
    print(path, len(data))


def cmd_table():
    path = sorted(glob.glob(os.path.join(CACHE, "packages-*.json")))[-1]
    with open(path, encoding="utf-8") as f:
        pk = json.load(f)
    t = table(pk)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"source": URL, "file": os.path.basename(path), "packages": len(pk),
                   "top": {g: rows[:8] for g, rows in t.items()}}, f, indent=1, ensure_ascii=False)
    print(len(pk), "packages in", os.path.basename(path))
    for g, rows in t.items():
        print(f"\n{g} ({len(rows)} packages)")
        for n, name, d in rows[:6]:
            print(f"  {n:>7} {name}: {d[:100]}")


if __name__ == "__main__":
    {"fetch": cmd_fetch, "table": cmd_table}.get(sys.argv[1] if len(sys.argv) > 1 else "table", cmd_table)()
