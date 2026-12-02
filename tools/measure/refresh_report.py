#!/usr/bin/env python3
"""Put the generated tables into research/measure_games.md, between their markers.

  refresh_report.py

Runs headline.py and tables.py and replaces the text between
  <!-- BEGIN headline --> ... <!-- END headline -->
  <!-- BEGIN tables --> ... <!-- END tables -->
  <!-- BEGIN moments --> ... <!-- END moments -->
  <!-- BEGIN rects --> ... <!-- END rects -->
  <!-- BEGIN jumps --> ... <!-- END jumps -->
  <!-- BEGIN obstructions --> ... <!-- END obstructions -->
so the numbers in those blocks are always the ones in research/measure_games.json. The prose is written by hand.
"""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
MD = os.path.join(ROOT, "research", "measure_games.md")


SH = {"thps34-pc-a": "A34", "thps34-pc-b": "B34", "thps34-pc-c": "C34", "thps12-pc-a": "A12", "thps12-pc-b": "B12"}


def run(script):
    return subprocess.run([sys.executable, "-I", os.path.join(HERE, script)], capture_output=True, text=True, check=True).stdout.strip()


def moments(J):
    out = ["| id | file | frames | seconds | what it shows | watch out |", "|---|---|---|---|---|---|"]
    for m in J["moments"]:
        s = m["seconds"]
        out.append(f"| {m['id']} | {os.path.basename(m['file'])} | {m['frames'][0]}-{m['frames'][1]} | {s[0]:.2f}-{s[1]:.2f} | {m['shows']} | {m['watch_out']} |")
    return "\n".join(out)


def rects(J):
    out = ["| film | what | x, y, w, h in the file's own pixels | read on |", "|---|---|---|---|"]
    name = {"thps34": "THPS 3+4 (2560x1440)", "thps12": "THPS 1+2 (1920x1080)", "skate3": "Skate 3 (640x360)", "sxl-trailer": "Skater XL trailer (1280x720)"}
    for q in J["hud_rects"]:
        out.append(f"| {name[q['game']]} | {q['what']} | {', '.join(str(v) for v in q['rect_source'])} | {q['read_on']} |")
    c = J["safe_crop_16_9"]
    out.append("")
    out.append("Crop that keeps the skater and drops score, timer, stance icon, notices and trick string (16:9):")
    out.append("")
    for k, v in c.items():
        if k != "note":
            out.append(f"- {k}: x {v[0]}, y {v[1]}, w {v[2]}, h {v[3]}")
    out.append("")
    out.append(c["note"])
    return "\n".join(out)


def jumps(J):
    out = ["| clip | between frames | kind | what |", "|---|---|---|---|"]
    for q in J["jumps"]:
        out.append(f"| {SH[os.path.basename(q['file'])[:-4]]} | {q['frames'][0]} -> {q['frames'][1]} | {q['kind']} | {q['what']} |")
    return "\n".join(out)


def obstructions(J):
    out = ["| clip | frames | kind | what |", "|---|---|---|---|"]
    for q in J["obstructions"]:
        out.append(f"| {SH[os.path.basename(q['file'])[:-4]]} | {q['frames'][0]}-{q['frames'][1]} | {q['kind']} | {q['what']} |")
    return "\n".join(out)


def main():
    J = json.load(open(os.path.join(ROOT, "research", "measure_games.json")))
    blocks = {"headline": run("headline.py"), "tables": run("tables.py"), "moments": moments(J), "rects": rects(J), "jumps": jumps(J), "obstructions": obstructions(J)}
    s = open(MD).read()
    for k, v in blocks.items():
        pat = re.compile(rf"(<!-- BEGIN {k} -->\n).*?(<!-- END {k} -->)", re.S)
        if not pat.search(s):
            sys.exit(f"marker {k} not found in {MD}")
        s = pat.sub(lambda m: m.group(1) + v + "\n" + m.group(2), s)
    open(MD, "w").write(s)
    print("refreshed", MD, len(s.splitlines()), "lines")


if __name__ == "__main__":
    main()
