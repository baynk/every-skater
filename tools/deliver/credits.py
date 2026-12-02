#!/usr/bin/env python3
"""The short credits for a page about the game: everything in it under CC BY or CC BY-SA, with its author and its link, read from SOURCES.md (which tools/build/sources.py writes).

  .venv/bin/python -I tools/deliver/credits.py                                prints them (Markdown)
  .venv/bin/python -I tools/deliver/credits.py --into deliver/page_text.md    puts them between <!-- credits --> and <!-- /credits -->

Nothing is typed here: a new row in SOURCES.md comes in with the next run. Tests: tools/deliver/test_credits.py.
"""
import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WHAT = {"Music": "Music", "Sound effects": "Sounds", "Ambience": "Sounds of places", "Rooms": "Rooms (impulse responses)", "Trees, plants and fittings": "Trees, plants and fittings",
        "Surfaces": "Surfaces", "Skies": "Skies", "Skater": "The skater", "Motion": "Motion", "Collections some of it was taken through": "By way of", "Type": "Type",
        "Engine and libraries": "Programs"}
BEFORE = """Everything named here was changed for the game: recordings were cut, filtered, levelled or looped and run through the rooms, songs were only coded again, motion was followed in the films, cleaned and put on our skater, of captured steps only numbers were taken, models and scans were reduced, fitted and recoloured. What was made of a share-alike work is offered under that work's licence. Nobody named here endorses the game."""
AFTER = """Made with %s (%s, %s); its logo is by %s (%s). All other borrowed things are CC0, public domain, MIT, BSD, Apache 2.0, SIL OFL or motion of the Carnegie Mellon University Motion Capture Database. LICENSES.txt inside the app has every single file with its licence in full."""


def rows(text):
    """(section, title, author, licence, link) of what ships and is CC BY or CC BY-SA, and the engine's own row."""
    out, top, sec, engine, logo = [], "", "", None, None
    for line in text.split("\n"):
        if line.startswith("# "):
            top = line[2:]
        elif line.startswith("## "):
            sec = line[3:]
        elif top == "Sources" and line.startswith("| "):
            c = [x.strip() for x in line.strip().strip("|").split(" | ")]
            if len(c) == 3 and c[0] == "Godot Engine logo":
                logo = (re.sub(r"^\d+, ", "", c[1]), c[2].replace("CC-BY-", "CC BY "))
            if len(c) != 7 or not c[0].startswith("“"):
                continue
            title = c[0][: c[0].index("”") + 1]
            if title.startswith("“Godot Engine"):
                engine = (title.strip("“”"), c[2], c[3])
            m = re.match(r"CC BY(-SA)? [\d.]+", c[2])
            if m:
                out.append((sec, title, c[1].replace("; ", ", "), m.group(0), c[3]))
    if not (out and engine and logo):
        sys.exit("SOURCES.md is not as it was: %d rows, engine %s, logo %s" % (len(out), engine, logo))
    return out, engine, logo


def said(text):
    r, engine, logo = rows(text)
    out = [BEFORE, ""]
    order = sorted({x[3] for x in r}, key=lambda n: ("SA" in n, -float(n.split()[-1])))
    for lic in order:
        kind, ver = re.match(r"CC (BY(?:-SA)?) ([\d.]+)", lic).groups()
        out += ["**[%s](https://creativecommons.org/licenses/%s/%s/)**%s" % (lic, kind.lower(), ver, " (share-alike)" if "SA" in kind else ""), ""]
        secs = []
        for x in r:
            if x[3] == lic and x[0] not in secs:
                secs.append(x[0])
        for sec in secs:
            by = {}
            for _, t, a, _, u in (x for x in r if x[3] == lic and x[0] == sec):
                by.setdefault(a, []).append("[%s](<%s>)" % (t, u))
            out.append("- %s: %s." % (WHAT[sec], "; ".join("%s by %s" % (", ".join(v), a.rstrip(".") if a.endswith(".") else a) for a, v in by.items())))
        out.append("")
    out.append(AFTER % (engine[0], engine[1], engine[2], logo[0], logo[1]))
    return "\n".join(out) + "\n"


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--into", default="")
    ap.add_argument("--sources", default=json.loads((ROOT / "deliver/facts.json").read_text(encoding="utf-8")).get("sources", "SOURCES.md"), help="the list of the app that is delivered")
    a = ap.parse_args()
    s = said((ROOT / a.sources).read_text(encoding="utf-8"))
    if not a.into:
        sys.stdout.write(s)
    else:
        p = ROOT / a.into
        t = p.read_text(encoding="utf-8")
        n = re.sub(r"(<!-- credits -->\n).*?(<!-- /credits -->)", lambda m: m.group(1) + s + m.group(2), t, flags=re.S)
        if "<!-- credits -->" not in t:
            sys.exit("%s has no place for them" % p)
        p.write_text(n, encoding="utf-8")
        print("%s: %d characters of credits" % (p, len(s)))
