#!/usr/bin/env python3
"""Writes INSTRUCTIONS.txt, which lies beside the zip: what has to be done before the first start, what it runs on, where it keeps things, how it goes away, and the keys. And puts the keys into the
page's text (deliver/page_text.md, between <!-- controls --> and <!-- /controls -->).

  .venv/bin/python -I tools/deliver/instructions.py [--out deliver/INSTRUCTIONS.txt] [--into deliver/page_text.md] [--beside rounds/03/build]
      [--facts PATH] [--game work/snap/NAME] [--answers JSON of facts.gd]

It says what index.html says in "Play" and "Controls", from the same deliver/facts.json and the same game (tools/deliver/facts.gd), as plain text. --beside: a copy goes there, too.
Tests: tools/deliver/test_instructions.py, test_credits.py (the page's text).
"""
import argparse
import os
import re
import shutil
import sys
import textwrap
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/deliver"))
from page import Page  # noqa: E402

WIDE = 78
WAYS = ["forward", "forward and right", "right", "back and right", "back", "back and left", "left", "forward and left"]


class Text(Page):
    def words(self, x):
        s = x if isinstance(x, str) else x["text"]
        s = re.sub(r"\{(\w+)\}", lambda m: str(self.n[m.group(1)]), s)
        s = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", r"\1 (\2)", s)
        return re.sub(r"\*([^*\n]+)\*", r"\1", s)

    def line(self, parts):
        """A line of the game's page as text: keys as they are called, the gamepad's button behind them."""
        out = ""
        for p in parts:
            if "words" in p:
                w = p["words"]
            else:
                w = (" %s " % {"or": "or", "and": "and"}.get(p.get("how"), "+")).join(p["keys"])
                w += " (%s)" % ", ".join(p["pad"]) if p["pad"] else ""
            out += ("" if not out or re.match(r"[.,;:]", w) else " ") + w
        return out

    def keys(self):
        """What the buttons do, as lines: (what, keyboard, gamepad, words)."""
        c = self.g["controls"]
        out = []
        for r in c["rows"]:
            out.append((r["what"], ", ".join(r["keys"]), ", ".join(r["pad"]), "Hold: %s. Let go: %s." % (r["hold"], r["let_go"])))
        for m in c["more"]:
            out.append((m["what"], m["before"] + ", ".join(m["keys"]), m["before"] + ", ".join(m["pad"]), ""))
        out.append(("Controls and tricks", c["pages"]["help_key"], "in the pause", ""))
        return out


def wrap(s, first="", rest=None, wide=WIDE):
    return textwrap.fill(s, wide, initial_indent=first, subsequent_indent=" " * len(first) if rest is None else rest, break_long_words=False, break_on_hyphens=False)


def instructions(p):
    g, c = p.f["game"], p.g["controls"]
    out = [p.f["name"].upper(), "", wrap(p.words(p.f["lead"])), ""] + ([wrap(p.words(p.f["once"])), ""] if "once" in p.f else [])
    out += ["Before the first run", ""]
    out += [wrap(p.words(x), "%d. " % (i + 1)) for i, x in enumerate(g["steps"])]
    for k, mark in (("asks", ""), ("needs", "- "), ("keeps", "- ")):
        out += ["", g[k]["head"], ""]
        out += [wrap(p.words(x), mark) + ("" if mark else "\n") for x in g[k]["text"]]
        if not mark:
            out[-1] = out[-1].rstrip("\n")
    out += ["", "The keys", ""]
    out += [wrap(p.words(x)) + "\n" for x in p.f["controls"]]
    for what, key, pad, said in p.keys():
        out.append(wrap("%s: %s on the keyboard, %s on a gamepad.%s" % (what, key, pad, " " + said if said else ""), "- "))
    out += ["", wrap(c["late"]), ""]
    if c["tricks"]:
        out += ["How each is done (gamepad in brackets)", ""]
        for t in c["tricks"]:
            out.append(wrap("%s: %s" % (t["what"], " ".join(p.line(x) for x in t["lines"])), "- "))
        out.append("")
    if c["recipes"]:
        r = c["recipes"]
        both = lambda k: " + ".join(k) if k else "nothing more"
        out += ["Which keys make which trick", ""]
        for k, head in (("flips", "Flips"), ("grabs", "Grabs")):
            out.append(wrap("%s. %s" % (head, r["said"].get(k, "")), "- "))
            out += [wrap("%s: %s" % (x["what"], both(x["keys"])), "    ") for x in r[k]]
        out.append(wrap("Grinds. %s" % r["said"].get("grinds", ""), "- "))
        out += [wrap("%s: edge on your left %s, edge on your right %s" % (x["what"], both(x["left"]), both(x["right"])), "    ") for x in r["grinds"]]
        if r["more"]:
            out.append("- More.")
            out += [wrap("%s: %s" % (x["what"], p.line(x["line"])), "    ") for x in r["more"]]
        out.append("")
    out += ["What a direction picks", ""]
    for w in c["wheels"]:
        n = ["none: " + w["names"][0]] + ["%s: %s" % (WAYS[i - 1], w["names"][i]) for i in range(1, 9) if w["names"][i]]
        out.append(wrap("%s%s. %s." % (w["head"], " (%s; mirrored for one on your left)" % w["note"] if w.get("note") else "", "; ".join(n[0:])), "- "))
    out += ["", "Whose work is in it", "", wrap("The page Sources in the game (on the title), and the files CREDITS.txt and LICENSES.txt inside the app: hold Control, click %s, Show Package Contents, Contents, Resources." % p.f["name"])]
    return re.sub(r"\n{3,}", "\n\n", "\n".join(out)).rstrip() + "\n"


def counts(p):
    """The numbers of the place and the size of the download, as a sentence or two."""
    z = p.dir / p.f["game"]["zip"]
    size = "The download is %d MB; unpacked it is %s GB." % (round(z.stat().st_size / 1e6), p.n["unpacked"]) if z.exists() else "[MAIN: the size of the download, when the zip is there]"
    return "There are %(districts)s districts, %(obstacles)s obstacles with a name, %(gaps)s gaps and %(goals)s goals. " % p.n + size + "\n"


def for_the_page(p):
    """The keys as a Markdown table."""
    out = ["| What | Keyboard | Gamepad | |", "|---|---|---|---|"]
    for what, key, pad, said in p.keys():
        out.append("| %s | %s | %s | %s |" % (what, key, pad, said))
    return "\n".join(out) + "\n\n" + p.g["controls"]["late"] + "\n"


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="deliver/INSTRUCTIONS.txt")
    ap.add_argument("--into", default="")
    ap.add_argument("--beside", default="")
    ap.add_argument("--facts", default=str(ROOT / "deliver/facts.json"))
    ap.add_argument("--page", default=str(ROOT / "index.html"), help="the page whose zip it is (its size is asked for)")
    ap.add_argument("--game", default=str(ROOT / "game"))
    ap.add_argument("--answers", default="")
    a = ap.parse_args()
    p = Text(a.facts, a.page, a.game if os.path.isabs(a.game) else str(ROOT / a.game), a.answers)
    out = ROOT / a.out
    out.write_text(instructions(p), encoding="utf-8")
    print("%s: %d lines, %d notes open" % (out, len(out.read_text().split("\n")), len(re.findall(r"\[MAIN:", out.read_text()))))
    if a.beside:
        shutil.copyfile(out, ROOT / a.beside / "INSTRUCTIONS.txt")
        print("and beside the zip: %s" % (ROOT / a.beside / "INSTRUCTIONS.txt"))
    if a.into:
        t = (ROOT / a.into).read_text(encoding="utf-8")
        if "<!-- controls -->" not in t:
            sys.exit("%s has no place for the keys" % a.into)
        for k, s in (("controls", for_the_page(p)), ("counts", counts(p))):
            t = re.sub(r"(<!-- %s -->\n).*?(<!-- /%s -->)" % (k, k), lambda m: m.group(1) + s + m.group(2), t, flags=re.S)
        (ROOT / a.into).write_text(t, encoding="utf-8")
        print("%s: the keys and the numbers are in it" % (ROOT / a.into))
