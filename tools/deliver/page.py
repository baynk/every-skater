#!/usr/bin/env python3
"""Writes index.html: one file with the game's own type, colours and pictures in it; the film and the zipped game lie beside it.

  .venv/bin/python -I tools/deliver/page.py                         deliver/facts.json -> index.html
  ... --facts ABS.json --out ABS.html --game work/snap/NAME         other facts, another place, a frozen copy of the game
  ... --answers ABS.json                                            what the game said already (facts.gd --out), instead of asking it again

What it says comes from deliver/facts.json. What the game knows best it is asked for (tools/deliver/facts.gd: the words of the controls card, the
names of keys and buttons, how many obstacles, gaps, goals there are), the thanks are game/CREDITS.txt word for word, sizes and lengths are those
of the files. [MAIN: ...] in the facts is a note that something is still to be said; it is shown, and listed at the end.
In texts: {obstacles} and the like are numbers, {name} is what the game is called, {zip} what its zip is called, [words](https://...) is a link, *words* stand out. Pictures are files, or {"film_at": seconds}.
Tests: tools/deliver/test_page.py. To look at it: tools/deliver/look.py
"""
import argparse
import base64
import html
import io
import json
import math
import os
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from urllib.parse import quote

from fontTools.ttLib import TTFont
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
WIDE = 1680                      # pixels a picture has at most: twice what a telephone shows, more than the column of a desk
FONTS = [("DINish", 400, "DINish-Regular"), ("DINish", 500, "DINish-Medium"), ("DINish Condensed", 400, "DINishCondensed-Regular"),
         ("DINish Condensed", 500, "DINishCondensed-Medium"), ("DINish Condensed", 700, "DINishCondensed-Bold")]
esc = html.escape


class Page:
    def __init__(self, facts, out, game, answers=""):
        self.f = json.loads(Path(facts).read_text(encoding="utf-8"))
        self.out, self.dir, self.game = Path(out), Path(out).resolve().parent, Path(game)
        self.g = json.loads(Path(answers).read_text(encoding="utf-8")) if answers else self.ask_the_game()
        self.n = self.count()

    # ---- what is known from elsewhere

    def ask_the_game(self):
        with tempfile.TemporaryDirectory() as d:
            p = os.path.join(d, "game.json")
            r = subprocess.run(["godot", "--headless", "--path", str(self.game), "-s", str(ROOT / "tools/deliver/facts.gd"), "--", "--out", p],
                               stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900)
            if not os.path.exists(p):
                sys.exit("the game did not answer:\n" + r.stdout.decode(errors="replace")[-2000:])
            return json.loads(Path(p).read_text(encoding="utf-8"))

    def count(self):
        n = dict(self.g["numbers"])
        n["sounds"] = len(json.loads((self.game / "audio/sfx_manifest.json").read_text())["files"])
        n["songs"] = len(json.loads((self.game / "audio/music_manifest.json").read_text())["tracks"])
        n["clips"] = len(json.loads((self.game / "anim/clips.json").read_text())["clips"])
        m = re.search(r"^(\d+) files ship\.", (ROOT / self.f.get("sources", "SOURCES.md")).read_text(encoding="utf-8"), re.M)
        n["files"] = int(m.group(1)) if m else "?"
        n.update(self.g["controls"]["pages"])
        z = self.dir / self.f["game"]["zip"]
        n["name"], n["zip"] = self.f["name"], z.name
        n["unpacked"] = "%.1f" % (sum(i.file_size for i in zipfile.ZipFile(z).infolist()) / 1e9) if z.exists() else "?"
        return n

    # ---- words

    def text(self, s):
        s = re.sub(r"\{(\w+)\}", lambda m: str(self.n[m.group(1)]), s)
        out = ""
        for part in re.split(r"(\[MAIN:[^\]]*\]|\[[^\]]+\]\(https?://[^)\s]+\)|\*[^*\n]+\*)", s):
            if part.startswith("[MAIN:"):
                out += '<mark>%s</mark>' % esc(part)
            elif part.startswith("[") and "](" in part:
                w, u = part[1:-1].split("](", 1)
                out += '<a href="%s">%s</a>' % (esc(u), esc(w))
            elif part.startswith("*") and part.endswith("*") and len(part) > 2:
                out += "<strong>%s</strong>" % esc(part[1:-1])
            else:
                out += esc(part, quote=False)
        return out

    def said(self, x, tag="p"):
        """A paragraph, or {text, from}: with the file it comes from."""
        if isinstance(x, str):
            return "<%s>%s</%s>" % (tag, self.text(x), tag)
        src = [x["from"]] if isinstance(x.get("from"), str) else x.get("from") or []
        head = "<strong>%s</strong> " % self.text(x["what"]) if x.get("what") else ""
        return "<%s>%s%s%s</%s>" % (tag, head, self.text(x["text"]), "".join(' <span class="from">%s</span>' % esc(s) for s in src), tag)

    # ---- pictures, type, film

    def jpeg(self, im, wide=WIDE, q=82):
        im = im.convert("RGB")
        if im.width > wide:
            im = im.resize((wide, round(im.height * wide / im.width)), Image.LANCZOS)
        b = io.BytesIO()
        im.save(b, "JPEG", quality=q, optimize=True, progressive=True)
        return "data:image/jpeg;base64," + base64.b64encode(b.getvalue()).decode(), im.width, im.height

    def frame(self, at):
        p = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(at), "-i", str(self.dir / self.f["film"]["file"]), "-frames:v", "1", "-f", "image2pipe", "-c:v", "png", "-"],
                           stdout=subprocess.PIPE, check=True)
        return Image.open(io.BytesIO(p.stdout))

    def picture(self, d, cls=""):
        im = self.frame(d["film_at"]) if "film_at" in d else Image.open(ROOT / d["file"])
        if "crop" in d:
            x, y, w, h = d["crop"]
            im = im.crop((round(x * im.width), round(y * im.height), round((x + w) * im.width), round((y + h) * im.height)))
        u, w, h = self.jpeg(im)
        cap = "<figcaption>%s</figcaption>" % self.text(d["caption"]) if d.get("caption") else ""
        return '<figure class="%s"><img src="%s" width="%d" height="%d" alt="%s">%s</figure>' % (cls, u, w, h, esc(d["alt"]), cap)

    def faces(self):
        out = []
        for fam, weight, name in FONTS:
            f = TTFont(self.game / "fonts" / (name + ".ttf"))
            f.flavor = "woff"
            b = io.BytesIO()
            f.save(b)
            out.append('@font-face{font-family:"%s";font-weight:%d;font-display:block;src:url(data:font/woff;base64,%s) format("woff")}' % (fam, weight, base64.b64encode(b.getvalue()).decode()))
        return "\n".join(out)

    def size(self, rel):
        p = self.dir / rel
        return "%d MB" % round(p.stat().st_size / 1e6) if p.exists() else "[MAIN: it is not there]"

    # ---- parts

    def head(self):
        f = self.f
        return '<header><h1>%s</h1><p class="under">%s</p><p class="lead">%s</p>%s</header>' % (
            esc(f["name"]), esc(f["under"]), self.text(f["lead"]), '<p class="once">%s</p>' % self.text(f["once"]) if "once" in f else "")

    def film(self):
        v = self.f["film"]
        href = quote(v["file"])
        u, w, h = self.jpeg(self.frame(v["poster_at"]))
        p = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height:format=duration", "-of", "json", str(self.dir / v["file"])], stdout=subprocess.PIPE, check=True)
        d = json.loads(p.stdout)
        vw, vh, secs = d["streams"][0]["width"], d["streams"][0]["height"], float(d["format"]["duration"])
        music = v["music"] if isinstance(v["music"], list) else [v["music"]]
        songs = "; ".join("%s by %s, %s" % (('<a href="%s">%s</a>' % (esc(m["link"]), self.text(m["title"]))) if m["link"].startswith("http") else self.text(m["title"]), self.text(m["artist"]), self.text(m["licence"])) for m in music)
        return """<section class="film" aria-label="The film"><video controls playsinline preload="metadata" width="%d" height="%d" poster="%s"><source src="%s" type="video/mp4"></video>
<div class="below"><p>%s</p><p>Music: %s.</p><p><a href="%s">The film as a file</a>, %d:%02d, %s.</p></div></section>""" % (
            vw, vh, u, href, self.text(v["caption"]), songs, href, int(secs // 60), int(round(secs)) % 60, self.size(v["file"]))

    def part(self, name, body, id_=""):
        return '<section id="%s"><h2>%s</h2><div class="body">%s</div></section>' % (id_ or re.sub(r"\W+", "-", name.lower()).strip("-"), esc(name), body)

    def play(self):
        g = self.f["game"]
        out = '<p class="get"><a href="%s">%s</a> <span>%s</span></p>' % (quote(g["zip"]), esc(os.path.basename(g["zip"])), self.size(g["zip"]))
        out += "<ol>%s</ol>" % "".join(self.said(x, "li") for x in g["steps"])
        out += "<h3>%s</h3>%s" % (esc(g["asks"]["head"]), "".join(self.said(x) for x in g["asks"]["text"]))
        for k in ("needs", "keeps"):
            out += "<h3>%s</h3><ul>%s</ul>" % (esc(g[k]["head"]), "".join(self.said(x, "li") for x in g[k]["text"]))
        return out

    def caps(self, names, pad, before=""):
        # (a stick or a direction of it is no button: words, as on the card)
        return " ".join('<kbd class="%s">%s</kbd>' % ("pad" if pad else "key", esc(before + n)) for n in names)

    def controls(self):
        c = self.g["controls"]
        out = '<p class="say">%s</p>' % esc(c["head"])
        out += "".join(self.said(x) for x in self.f["controls"])
        out += "<p>%s opens two pages of it in the game at any time, “How to do it” and “Tricks you can do now”; with a gamepad they are in the pause (%s). Below, keys are square and the buttons of a gamepad round.</p>" % (
            self.caps([c["pages"]["help_key"]], False), self.caps([c["pages"]["pause_pad"]], True))
        out += '<div class="verbs" role="table" aria-label="What each button does"><div class="vh" role="row"><span role="columnheader">What</span><span role="columnheader">Keyboard</span><span role="columnheader">Gamepad</span><span role="columnheader">Hold</span><span role="columnheader">Let go</span></div>'
        for r in c["rows"]:
            out += ('<div class="v" role="row"><b role="rowheader">%s</b><span role="cell" class="kk">%s</span><span role="cell" class="kk">%s</span><span role="cell" class="h"><i>Hold: </i>%s</span><span role="cell" class="l"><i>Let go: </i>%s</span></div>'
                    % (esc(r["what"]), self.caps(r["keys"], False), self.caps(r["pad"], True), esc(r["hold"]), esc(r["let_go"])))
        out += "</div><p>%s</p><ul class='more'>" % esc(c["late"])
        for m in c["more"]:
            out += '<li><b>%s</b><span class="kk">%s %s</span></li>' % (esc(m["what"]), self.caps(m["keys"], False, m["before"]), self.caps(m["pad"], True, m["before"]))
        out += "</ul>"
        if c["tricks"]:
            out += "<h3>How each is done</h3><dl class='tricks'>%s</dl>" % "".join("<dt>%s</dt><dd>%s</dd>" % (esc(t["what"]), "<br>".join(self.line(x) for x in t["lines"])) for t in c["tricks"])
        if c["recipes"]:
            out += self.recipes(c["recipes"])
        out += "<h3>What a direction picks</h3><div class='wheels'>%s</div>" % "".join(self.wheel(w, i) for i, w in enumerate(c["wheels"]))
        return out

    def line(self, parts):
        """A line of the game's page: words, and keys in it."""
        out = ""
        for p in parts:
            if "words" in p:
                w = p["words"]
                out += ("" if not out or re.match(r"[.,;:]", w) else " ") + esc(w, quote=False)
            else:
                caps = (" %s " % esc({"or": "or", "and": "and", "+": "+"}.get(p.get("how"), "+"))).join(self.caps([k], False) for k in p["keys"])
                out += (" " if out else "") + caps + (" " + self.caps(p["pad"], True) if p["pad"] else "")
        return out

    def recipes(self, r):
        """Which keys make which trick (src/ui/recipes.gd): flips and grabs, and the grinds for an edge on either side."""
        both = lambda k: " + ".join(self.caps([x], False) for x in k) if k else "nothing more"
        out = "<h3>Which keys make which trick</h3>"
        for k, head in (("flips", "Flips"), ("grabs", "Grabs")):
            out += "<p class='kind'>%s. %s</p><ul class='more'>%s</ul>" % (head, esc(r["said"].get(k, "")), "".join('<li><b>%s</b><span class="kk">%s</span></li>' % (esc(x["what"]), both(x["keys"])) for x in r[k]))
        out += "<p class='kind'>Grinds. %s</p>" % esc(r["said"].get("grinds", ""))
        out += '<div class="edges" role="table" aria-label="Which keys make which grind"><div class="eh" role="row"><span role="columnheader">Grind</span><span role="columnheader">Edge on your left</span><span role="columnheader">Edge on your right</span></div>'
        for x in r["grinds"]:
            out += '<div class="e" role="row"><b role="rowheader">%s</b><span role="cell" class="kk">%s</span><span role="cell" class="kk">%s</span></div>' % (esc(x["what"]), both(x["left"]), both(x["right"]))
        out += "</div>"
        if r["more"]:
            out += "<p class='kind'>More</p><dl class='tricks'>%s</dl>" % "".join("<dt>%s</dt><dd>%s</dd>" % (esc(x["what"]), self.line(x["line"])) for x in r["more"])
        return out

    def wheel(self, w, i):
        cx, cy, R = 172.0, 118.0, 66.0
        s = '<svg viewBox="0 0 344 236" role="img" aria-labelledby="w%d"><title id="w%d">%s%s</title><circle cx="%g" cy="%g" r="%g" class="ring"/>' % (i, i, esc(w["head"]), esc(", " + w["note"]) if w.get("note") else "", cx, cy, R)
        for k in range(8):
            n = w["names"][k + 1]
            if not n:
                continue
            a = -math.pi / 2 + k * math.pi / 4
            dx, dy = math.cos(a), math.sin(a)
            s += '<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" class="tick"/>' % (cx + dx * (R - 9), cy + dy * (R - 9), cx + dx * (R + 7), cy + dy * (R + 7))
            x, y = cx + dx * (R + 15), cy + dy * (R + 15) + (-2 if dy < -0.9 else (16 if dy > 0.9 else 6))
            s += '<text x="%.1f" y="%.1f" text-anchor="%s">%s</text>' % (x, y, "start" if dx > 0.3 else ("end" if dx < -0.3 else "middle"), esc(n))
        s += '<text x="%g" y="%g" text-anchor="middle" class="mid">%s</text></svg>' % (cx, cy + 6, esc(w["names"][0]))
        note = " <span>(%s)</span>" % esc(w["note"]) if w.get("note") else ""
        return "<figure class='wheel'><figcaption>%s%s</figcaption>%s</figure>" % (esc(w["head"]), note, s)

    def built(self):
        return "<dl>%s</dl>" % "".join("<dt>%s</dt>%s" % (self.text(x["what"]), self.said({k: v for k, v in x.items() if k != "what"}, "dd")) for x in self.f["built"])

    def rounds(self):
        out = ""
        for r in self.f["rounds"]:
            out += "<h3>%s <span>%s</span></h3>" % (self.text(r["name"]), self.text(r.get("when", "")))
            if r.get("text"):
                out += self.said(r)
            if r.get("found") or r.get("changed"):
                # (one list much longer than the other would stand beside an empty column: then one above the other, each in two)
                n = [sum(len(x if isinstance(x, str) else x["text"]) for x in r.get(k, [])) for k in ("found", "changed")]
                out += '<div class="two%s">%s</div>' % (" long" if max(n) > 1.8 * max(1, min(n)) and max(n) > 1500 else "", "".join('<div><p class="kind">%s</p><ul>%s</ul></div>' % (t, "".join(self.said(x, "li") for x in r[k]))
                                                             for k, t in (("found", "What was found"), ("changed", "What was changed")) if r.get(k)))
        return out

    def goal(self):
        return "<ol class='goal'>%s</ol>" % "".join("<li>%s <b>%s.</b>%s</li>" % (self.text(x["ask"]), self.text(x["state"][0].upper() + x["state"][1:]) if not x["state"].startswith("[") else self.text(x["state"]),
                                                    (" " + self.said({k: v for k, v in x.items() if k in ("text", "from")}, "span")) if x.get("text") else "") for x in self.f["goal"])

    def behind(self):
        return "<ul>%s</ul>" % "".join(self.said(x, "li") for x in self.f["behind"])

    def credits(self):
        """CREDITS.txt, word for word: "# " is a heading; a line at the margin begins something, unless its first word had no room on the line before
        (then it goes on with it); four spaces go on with it, or, after a licence that stands alone, are one thing each; eight go on with that."""
        out, para, items = [], None, None
        lines = (self.game / "CREDITS.txt").read_text(encoding="utf-8").split("\n")
        full = max(len(x) for x in lines if not x.startswith("# "))

        def links(s):
            s = esc(s, quote=False)
            return re.sub(r"(?<![\w/@.])((?:[a-z0-9-]+\.)+(?:com|org|net|cc|io|co|edu|nl)(?:/[\w~!$&+,;=:%./-]*[\w/])?)", lambda m: '<a href="https://%s">%s</a>' % (m.group(1), m.group(1).replace("/", "/<wbr>")), s)

        def close():
            nonlocal para, items
            if items is not None:
                out.append("<p class='lic'>%s</p><ul>%s</ul>" % (links(para), "".join("<li>%s</li>" % links(x) for x in items)))
            elif para is not None:
                out.append("<p>%s</p>" % links(para))
            para = items = None

        was = ""
        for line in lines:
            t = line.strip()
            if not t:
                close()
            elif line.startswith("# "):
                close()
                out.append("</div><h3>%s</h3><div class='cols'>" % esc(t[2:]))
            elif line.startswith("        ") and items:
                items[-1] += " " + t
            elif line.startswith("    ") and para is not None:
                alone = re.fullmatch(r"(CC BY(-SA)? [\d.]+|CC0 1\.0|MIT|Apache 2\.0|BSD 3-Clause)(, share-alike)?", para)
                if alone or items is not None:
                    items = (items or []) + [t]
                else:
                    para += " " + t
            elif para is not None and items is None and len(was) + 1 + len(t.split()[0]) > full:
                para += " " + t
            else:
                close()
                para = t
            was = line
        close()
        return "<div class='cols'>%s</div>" % "".join(out)

    def write(self):
        f = self.f
        pics = f.get("pictures", {})
        pic = lambda k: self.picture(pics[k], "wide") if k in pics else ""
        col = self.g["colours"]
        css = (Path(__file__).with_name("page.css").read_text(encoding="utf-8").replace("/*FACES*/", self.faces()))
        for k, v in col.items():
            css = css.replace("$" + k, "#" + v)
        ofl = (self.game / "fonts/DINish-OFL.txt").read_text(encoding="utf-8").replace("--", "- -")
        nav = [("Play", "play"), ("Controls", "controls"), ("Built with, and why", "built"), ("The rounds", "rounds"), ("Still behind", "behind"), ("Sources and credits", "credits")]
        body = self.head() + self.film()
        body += '<nav aria-label="On this page"><ul>%s</ul></nav>' % "".join('<li><a href="#%s">%s</a></li>' % (i, esc(n)) for n, i in nav)
        body += self.part("Play", self.play(), "play") + self.part("Controls", self.controls(), "controls") + pic("place")
        body += self.part("The place", "".join(self.said(x) for x in f["place"]), "place") + pic("built")
        body += self.part("Built with, and why", self.built(), "built") + pic("rounds")
        body += self.part("The rounds", self.rounds(), "rounds") + pic("behind")
        body += self.part("The goal, point by point", self.goal(), "goal") + self.part("Still behind", self.behind(), "behind")
        body += self.part("Sources and credits", "".join(self.said(x) for x in f["credits"]) + self.credits(), "credits")
        page = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>%s</title>
<!-- Set in DINish. %s -->
<style>
%s
</style>
</head>
<body>
<main>
%s
</main>
</body>
</html>
""" % (esc(f["name"]), ofl, css, body)
        self.out.write_text(page, encoding="utf-8")
        plain = html.unescape(re.sub(r"<[^>]+>", "", page[page.index("<body>"):]))
        notes = re.findall(r"\[MAIN:[^\]]*\]", plain)
        print("%s: %.1f MB, %d notes open" % (self.out, len(page.encode()) / 1e6, len(notes)))
        for x in notes:
            print("   ", x)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--facts", default=str(ROOT / "deliver/facts.json"))
    ap.add_argument("--out", default=str(ROOT / "index.html"))
    ap.add_argument("--game", default=str(ROOT / "game"))
    ap.add_argument("--answers", default="")
    a = ap.parse_args()
    Page(a.facts, a.out, a.game if os.path.isabs(a.game) else str(ROOT / a.game), a.answers).write()
