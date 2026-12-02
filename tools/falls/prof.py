#!/usr/bin/env python3
"""Every function of a copy's fall.gd (and afoot.gd, session.gd, ...) timed, what it calls included: prof.py GAMEDIR [src/game/fall.gd ...]
The copy is changed: `static var PROF` {name: [calls, microseconds]} of the first file, which tests/t26_cost.gd --prof prints for the dear pictures."""
import re, sys
g = sys.argv[1]
files = sys.argv[2:] or ["src/game/fall.gd", "src/game/afoot.gd", "src/game/session.gd", "src/audio/skate_sound.gd", "src/game/film.gd", "src/art/follow.gd"]
FN = re.compile(r"^(static )?func (\w+)\((.*)\)( -> [\w\[\], ]+)?:\s*$")
for path in files:
    p = f"{g}/{path}"
    src = open(p).read().split("\n")
    if any("PROF_ON" in l for l in src):
        continue
    tag = path.split("/")[-1][:-3]
    out, i = [], 0
    text = "\n".join(src)
    for l in src:
        m = FN.match(l)
        if not m or m.group(2).startswith("_init") or m.group(2) in ("new",):
            out.append(l)
            continue
        st, name, args, ret = m.group(1) or "", m.group(2), m.group(3), m.group(4) or ""
        # (names of the arguments: up to ':' or '=' of each, commas in brackets do not part them)
        parts, d, cur = [], 0, ""
        for ch in args:
            if ch in "([{":
                d += 1
            if ch in ")]}":
                d -= 1
            if ch == "," and d == 0:
                parts.append(cur)
                cur = ""
            else:
                cur += ch
        if cur.strip():
            parts.append(cur)
        names = [re.split(r"[:=]", q)[0].strip() for q in parts]
        # (a function that waits cannot be timed so)
        body = text[text.index(l) + len(l):]
        end = re.search(r"\n(static )?func |\n(class|const|var) ", body)
        if "await " in body[: end.start() if end else len(body)] or "super." in body[: end.start() if end else len(body)]:
            out.append(l)
            continue
        void = ret.strip() in ("", "-> void") and not re.search(r"\n\s+return [^\n]", body[: end.start() if end else len(body)])
        call = f"{name}__({', '.join(names)})"
        out.append(l)
        out.append("\tvar t__ := Time.get_ticks_usec()")
        if void:
            out.append("\t" + call)
        else:
            t = ret.replace("->", "").strip()
            out.append(f"\tvar r__{': ' + t if t else ''} = {call}" if t else f"\tvar r__ = {call}")
        out.append(f"\tvar e__: Array = Fall.PROF.get_or_add(\"{tag}.{name}\", [0, 0])")
        out.append("\te__[0] += 1")
        out.append("\te__[1] += Time.get_ticks_usec() - t__")
        if not void:
            out.append("\treturn r__")
        out.append("")
        out.append(f"{st}func {name}__({args}){ret}:")
    s = "\n".join(out)
    if tag == "fall":
        s = re.sub(r"(class_name Fall[^\n]*\nextends [^\n]*\n|extends [^\n]*\nclass_name Fall[^\n]*\n)", r"\1\nstatic var PROF := {}   # PROF_ON\n", s, count=1)
    else:
        s += "\n# PROF_ON\n"
    open(p, "w").write(s)
    print(path, len(out) - len(src), "lines more")
