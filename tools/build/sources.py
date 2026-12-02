#!/usr/bin/env python3
"""The list of sources, written from the desks' own records, so that no credit is typed twice.

  .venv/bin/python -I tools/build/sources.py             writes SOURCES.md, game/CREDITS.txt and game/LICENSES.txt
  ... --check                                            writes nothing; exit 1 if one of the three is not what it would write
  ... --game work/snap/NAME                              lists a frozen copy instead of game/ (and writes its two texts there)

tools/build/test_sources.py reads the same records by itself and says whether the list is complete and right.

Where the facts are from:
  sounds      game/audio/sfx_manifest.json; the day each was taken: research/sources_sound.md
  songs       game/audio/music_manifest.json; day: research/sources_assets.md; what to be careful of: research/music.md
  pictures    research/sources_art.md (what is in which file, and what was done); titles and days: research/sources_assets.md
  skater      research/sources_characters.md, written out in skater() below because it is prose; day: when the file came to this Mac
  motion      game/anim/clips.json and research/track/<segment>.json; days: research/track/open_sources.json, refs/clips/README.md
  engine      asked of the engine itself (tools/build/licences.gd); what is in its program besides: engine() below
  type        the fonts' own name tables
  references  refs/README.md and PHOTOS below, refs/clips/README.md, research/track/open_sources.json, refs/clips/style-notes
  tools       TOOLS and MODELS below (each licence read on the page that is named), research/sources_sound.md, what the packages in .venv say
  own work    OWN below: what, by which tools, which files. A file that is neither borrowed nor in OWN stays off the list,
              is named under "To settle", and fails the test.
"""
import argparse
import fnmatch
import importlib.metadata
import json
import os
import re
import subprocess
import sys
import tempfile
import textwrap
import time
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/build"))
import names  # noqa: E402

CMU = "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217."

NOTICES = ["Portions of this software are copyright © 1996-2025 The FreeType Project (www.freetype.org). All rights reserved.",
           "This software is based in part on the work of the Independent JPEG Group."]

# licence -> (link, what it asks)
CREDIT = "credit, a link to the licence, and to say what was changed"
LICENCES = {
    "CC0 1.0": ("https://creativecommons.org/publicdomain/zero/1.0/", "nothing"),
    "Public Domain Mark 1.0": ("https://creativecommons.org/publicdomain/mark/1.0/", "nothing (the mark is its uploader's word that no rights are left)"),
    "Public domain (CC dedication)": ("https://creativecommons.org/licenses/publicdomain/", "nothing"),
    "CC BY 2.0": ("https://creativecommons.org/licenses/by/2.0/", CREDIT),
    "CC BY 2.5": ("https://creativecommons.org/licenses/by/2.5/", CREDIT),
    "CC BY 3.0": ("https://creativecommons.org/licenses/by/3.0/", CREDIT),
    "CC BY 4.0": ("https://creativecommons.org/licenses/by/4.0/", CREDIT),
    "CC BY-SA 2.5": ("https://creativecommons.org/licenses/by-sa/2.5/", CREDIT + "; what is made from it stays under this licence"),
    "CC BY-SA 3.0": ("https://creativecommons.org/licenses/by-sa/3.0/", CREDIT + "; what is made from it stays under this licence"),
    "CC BY-SA 4.0": ("https://creativecommons.org/licenses/by-sa/4.0/", CREDIT + "; what is made from it stays under this licence"),
    "MIT": ("https://opensource.org/license/mit", "its notice, with the program"),
    "SIL OFL 1.1": ("https://openfontlicense.org", "its notice and its text with the font; the font is not sold by itself"),
    "Apache 2.0": ("https://www.apache.org/licenses/LICENSE-2.0", "its text, with the program"),
    "BSD 3-Clause": ("https://opensource.org/license/bsd-3-clause", "its notice, with the program"),
    "ODC-By 1.0": ("https://opendatacommons.org/licenses/by/1-0/", "to say that the collection was used"),
    "CMU mocap terms": ("https://mocap.cs.cmu.edu", "its sentence of thanks"),
    "not free: the mark of Every": ("https://every.to", "to stay as it is, and to be nowhere but here"),
}
MARK = "not free: the mark of Every"                                             # no licence: marks() only

UNKNOWN = ("", "**not one of the licences under which a thing may ship**")


def terms(licence):
    return LICENCES.get(licence, UNKNOWN)


def by_link(u):
    """The licence a Creative Commons link stands for."""
    m = re.search(r"licenses/([a-z-]+)/(\d\.\d)", u or "")
    if m:
        return "CC %s %s" % (m.group(1).upper(), m.group(2))
    return next((k for k, v in LICENCES.items() if "creativecommons" in v[0] and v[0].split("//")[1].rstrip("/") in (u or "")), "")


# What is our own: section, what, tools that make it ([] = by hand, kept in git), files.
ART = "tools/art/"
OWN = [
    ("Board", "The board's shape: deck, trucks, wheels, bolts", ["tools/board/make_board.py", "tools/art/gd/bare.gd"], ["assets/board/board.glb", "assets/board/board_bare.scn"]),
    ("Board", "The board's pictures: grip tape, plies, underside, trucks, wheels, tread (drawn by the script; no photograph in them)", ["tools/board/textures.py"],
     ["assets/board/%s.png" % n for n in ("grip", "grip_n", "grip_orm", "ply", "tread", "truck", "truck_orm", "under", "under_orm", "wheel")]),
    ("Skater: our own part", "T-shirt, jeans, tab and eyelashes: pattern, drape and pictures", ["tools/char/hero"],
     ["char/hero/hero_%s.%s" % (n, e) for p in ("Tshirt", "Trousers", "Tab") for n, e in ((p + "_albedo", "jpg"), (p + "_normal", "png"), (p + "_orm", "jpg"))] + ["char/hero/hero_Lash_albedo.png"]),
    ("Skater: our own part", "Rig, weights, corrective shapes, and the putting together of everything in the model", ["tools/char/hero/glb.py"], ["char/hero/hero.glb"]),
    ("Skater: our own part", "What the moving cloth has to know about the garments and the body under them", ["tools/char/hero/cloth_data.py"], ["char/hero/cloth.bin"]),
    ("Motion: our own part", "Cleaning the tracked clips, putting them on the skater, mirroring", ["tools/track", "tools/anim/build_clips.py"], ["anim/clips.json"]),
    ("Motion: our own part", "Getting up after a fall, keyed by hand: times and poses read by eye off a skater after a slam (refs/clips/real/raw-mayhem-2021.mp4, 32.7 to 34.9 s, no open licence: see References); nothing of the film is in the game",
     ["tools/anim/build_lunges.py"], ["anim/getups.json"]),
    ("Motion: our own part", "Cutting a stride on foot and how he stands, putting them on the skater", ["tools/anim/build_run.py"], ["anim/run.json"]),
    ("Motion: our own part", "Key poses of the skater", [], ["anim/poses.json"]),
    ("Motion: our own part", "Bodies of the airs that last and the courses of their free arm: keyed by hand as numbers, drawn as stick figures; from no clip and no film", ["tools/anim/big_air_keys.py"], ["anim/big_air.json"]),
    ("Place", "Walls, floors, ledges, rails and ground of the zones, as bare shapes", ["tools/level/build.py", "tools/level/export.py", "tools/level/zones"], ["level/vis/*.glb"]),
    ("Place", "What wheels and bodies touch, which edges can be ground, places and their names", ["tools/level/build.py", "tools/level/export.py"], ["level/col.bin", "level/col.json", "level/edges.json", "level/meta.json"]),
    ("Place", "Buildings, trims, machines, pipes, gratings, letters, ivy stems, river, land and far bank, as meshes (lettering cut from DINish)",
     [ART + n for n in ("geometry.py", "dress.py", "hallfit.py", "lamps.py", "meshkit.py", "windows.py", "ivy.py", "land.py", "wear.py", "bl_text.py", "paintwork.py", "coats.py", "drifts.py", "puddles.py", "plates.py", "tiles.py", "export.py")],
     ["art/world/world.res"]),
    ("Place", "Letters, figures and marks painted on the place, as distances to their edges (set in DINish, cut as stencils)", [ART + "letters.py"], ["art/tex/letters.res"]),
    ("Place", "Shapes that only cast shadows", [ART + "casters.py"], ["art/world/casters.res"]),
    ("Place", "Where the fallen leaves lie", [ART + "leaves.py"], ["art/props/leaves.res"]),
    ("Place", "Our shaders as Godot (MIT, see there) translates them for the graphics card, made beforehand by the engine itself", ["tools/build/shaders.py"], ["art/made/shaders.bin", "art/made/shaders.json"]),
    ("Place", "Which of the skater's own triangles his shadow is drawn with (of his meshes, for which see there)", [ART + "gd/him.gd"], ["art/props/him_shade.res"]),
    ("Place", "Where the cards of the far trees stand", [ART + "export.py"], ["art/props/far.res"]),
    ("Place", "Spruces, needle by needle; levels of detail and standing places of plants and fittings", [ART + "spruce.py", ART + "props.py"], ["art/props/props.res", "art/tex/spruce.res"]),
    ("Place", "Signs, enamel plates, gauges, frieze, gable and gate lettering (set in DINish)", [ART + "signs.py", ART + "plates.py"],
     ["art/tex/%s.res" % n for n in ("p_signs_a", "p_signs_n", "decal_frieze", "decal_gable", "decal_no")]),
    ("Place", "Glazed tiles below the copings and round the hall's bowl", [ART + "tiles.py"], ["art/tex/tile_%s_%s.res" % (n, k) for n in ("ox", "pool") for k in "an"]),
    ("Place", "Marble, mosaic, grime, wheel marks, worn edges, waves (drawn by the script)", [ART + "textures.py"],
     ["art/tex/%s.res" % n for n in ("marble_a", "marble_n", "mosaic_a", "mosaic_n", "grunge", "marks", "wear_edge", "waves_n")]),
    ("Place", "Light, dirt and moss of the dams beyond the walls", [ART + "dam.py"], ["art/tex/dam_light.res"]),
    ("Light", "What the wet patches mirror, photographed in the game", [ART + "puddles.py", ART + "gd/mirror.gd"], ["art/light/wet.res"]),
    ("Light", "What the sun sees of the place (how far it is to the first thing on every ray of it)", [ART + "gd/sundepth.gd"], ["art/light/sun_depth.res"]),
    ("Light", "Baked light, masks, irradiance, shafts of light, heights, where people skate", [ART + n for n in ("bl_bake.py", "light.py", "masks.py", "probes.py", "shafts.py", "air.py", "traffic.py", "gd/build.gd")],
     ["art/light/%s.res" % n for n in ("height", "lightmap", "masks", "shaft_0", "shaft_1", "traffic", "vol_b", "vol_g", "vol_l", "vol_r")]),
    ("Sound: our own part", "The list of sounds: which file is which, its surface and its strength", ["tools/audio/build_library.py"], ["audio/sfx_manifest.json"]),
    ("Sound: our own part", "The list of rooms", ["tools/audio/rooms.py"], ["audio/room_manifest.json"]),
    ("Sound: our own part", "The list of songs", ["tools/audio/build_music.py"], ["audio/music_manifest.json"]),
    ("Sound: our own part", "Mixing desk: buses and their effects", [], ["audio/bus_layout.tres"]),
    ("Screens", "The plan of the place, drawn from the level and its baked light", ["tools/ui/plan_draw.py"], ["plan/plan.bin", "plan/plan.json", "plan/tone.png"]),
    ("Screens", "The picture behind the title on a first start, taken with the game's own camera in its own place", ["tools/ui/still.py"], ["src/ui/still.res"]),
    ("Screens", "The film of the splash: a moment of one of our own runs, drawn by the game's own engine, without sound", ["tools/ui/splash_film.py", "tools/ui/splash_film.gd"], ["src/ui/splash.ogv"]),
    ("Screens", "Where lamps and signs stand, so that no word lies over one (from the world's own files)", ["tools/ui/signs.py"], ["plan/signs.json"]),
    ("Screens", "Lines to find, chosen from those our own program has skated in the place", ["tools/ui/lines.py"], ["plan/lines.json"]),
    ("Screens", "The app's icon (drawn by the script)", ["tools/ui/icon.py"], ["icon/icon.png"]),
    ("Texts", "The page \"Sources\" in the game, and the licences and notices that come along", ["tools/build/sources.py"], ["CREDITS.txt", "LICENSES.txt"]),
]
# Pages that name no author, only who put the thing there (seen on them on 2026-11-25). That is not the same: these stay "To settle".
UPLOADED = {
    "https://archive.org/details/A2D2Skate": "Anderw2, 2006-01-15",
    "https://archive.org/details/ReBruce": "BR Cinema, 2007-02-21",
}
CODE = {".gd": "scripts", ".gdshader": "shaders", ".gdshaderinc": "shaders", ".tscn": "scenes"}
RESOURCES = set(CODE) | set(".tres .res .scn .glb .gltf .obj .fbx .png .jpg .jpeg .webp .svg .bmp .tga .hdr .exr .dds .ktx .wav .ogg .mp3 .ttf .otf .woff .woff2 .fnt .json .glsl .ogv .mesh .anim .material .po".split())


def read(p):
    p = Path(p)
    return p.read_text(encoding="utf-8") if p.exists() else ""


def load(p):
    return json.loads(read(p) or "{}")


def cells(line):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def cell(s):
    return re.sub(r"\s+", " ", str(s).replace("|", "/")).strip()


def canon(licence):
    l = re.sub(r"\s+\((?!CC dedication).*$", "", licence.strip())
    return {"CC0": "CC0 1.0"}.get(l, l)


def person(a):
    """An author as a manifest has it, without web escapes, the part he played, or the rest of a mail address."""
    a = re.sub(r"@\S*$", "", unquote(a or "").strip())
    return re.sub(r"^(sound|video|photo)[^:]*:\s*", "", a, flags=re.I)


def born(path, known):
    """The day a download came to this Mac. `known` is that day as it was read on 2026-11-25, for a copy without the downloads."""
    p = Path(path).expanduser()
    # (what was unpacked has the day it was packed on: nothing came before it was known)
    return max(known, time.strftime("%Y-%m-%d", time.localtime(p.stat().st_birthtime))) if p.exists() else known


@dataclass
class Thing:
    section: str
    title: str
    author: str
    licence: str
    link: str
    taken: str
    changed: str
    ships: dict                                                                  # file -> what of it ([] = all of it)
    about: str = ""                                                              # after the title
    note: str = ""                                                               # after the licence
    more: dict = field(default_factory=dict)

    def __post_init__(self):
        self.title = cell(self.title).replace("“", '"').replace("”", '"')
        self.author, self.changed, self.about = cell(self.author), cell(self.changed), cell(self.about)

    @property
    def alike(self):
        return "SA" in self.licence

    @property
    def asks(self):
        return terms(self.licence)[1] != "nothing" and not self.licence.startswith("Public")

    @property
    def files(self):
        return [p for p in self.ships if not p.startswith("app:")]

    def row(self):
        notes = (["share-alike"] if self.alike else []) + ([self.note] if self.note else []) + ([self.more["order"]] if "order" in self.more else [])
        ships = ", ".join("`%s`%s" % (p, " (%s)" % ", ".join(v) if v else "") for p, v in self.ships.items())
        return "| “%s”%s | %s | %s%s | %s | %s | %s | %s |" % (
            self.title, " (%s)" % self.about if self.about else "", self.author, self.licence, " (%s)" % "; ".join(notes) if notes else "", self.link, self.taken, self.changed, ships)


class Game:
    def __init__(self, game):
        self.dir = Path(game)
        presets = read(self.dir / "export_presets.cfg")
        pats = lambda k: [x.strip() for x in (re.search(r'^%s="(.*)"$' % k, presets, re.M) or [0, ""])[1].split(",") if x.strip()]
        inc, exc = pats("include_filter"), pats("exclude_filter")
        hit = lambda f, ps: any(fnmatch.fnmatch(f, p) or fnmatch.fnmatch("res://" + f, p) for p in ps)
        self.ships = []
        for d, dirs, fs in os.walk(self.dir):
            dirs[:] = sorted(x for x in dirs if not x.startswith("."))
            for f in fs:
                r = str(Path(d, f).relative_to(self.dir))
                if f.startswith(".") or r in ("project.godot", "export_presets.cfg") or r.endswith((".import", ".uid")) or hit(r, exc):
                    continue
                if Path(r).suffix.lower() in RESOURCES or hit(r, inc):
                    self.ships.append(r)
        self.ships = sorted(set(self.ships) | {"CREDITS.txt", "LICENSES.txt"})
        icons = [re.search(r'^%s="([^"]+)"' % k, t, re.M) for t, k in ((presets, "application/icon"), (read(self.dir / "project.godot"), "config/macos_native_icon"), (read(self.dir / "project.godot"), "config/icon"))]
        self.name = names.name_of(str(self.dir))
        self.icon = next((m.group(1).replace("res://", "") for m in icons if m), "")
        self.list = self.ships + ([self.icon] if self.icon and self.icon not in self.ships and (self.dir / self.icon).exists() else [])   # it may be of a kind that goes into the app, not into its pack


# ------------------------------------------------------------------------------------------------ what was borrowed

def engine_says(cache={}):
    if not cache:
        with tempfile.TemporaryDirectory(prefix="licences") as d:
            Path(d, "project.godot").write_text('config_version=5\n\n[application]\n\nconfig/name="licences"\n')
            out = Path(d, "out.json")
            subprocess.run(["godot", "--headless", "--path", d, "-s", str(ROOT / "tools/build/licences.gd"), "--", str(out)], check=True, capture_output=True, timeout=600)
            cache.update(json.loads(out.read_text()))
    return cache


# In the engine's program though not in the engine's own list, seen in the built program itself (test_sources.py --app looks again).
# name, whose, licence, link, its notice, what it is for
INSIDE = [
    ("MoltenVK", "The Brenwill Workshop Ltd.", "Apache 2.0", "https://github.com/KhronosGroup/MoltenVK", "Copyright (c) 2015-2026 The Brenwill Workshop Ltd.", "draws through Metal"),
    ("cereal", "Randolph Voorhies; Shane Grant", "BSD 3-Clause", "https://github.com/USCiLab/cereal", "Copyright (c) 2013-2022, Randolph Voorhies, Shane Grant", "part of MoltenVK"),
    ("SPIRV-Tools", "The Khronos Group", "Apache 2.0", "https://github.com/KhronosGroup/SPIRV-Tools", "(its licence file names no owner; published by the Khronos Group)", "part of MoltenVK"),
    ("objc2, objc2-foundation, objc2-app-kit, objc2-encode", "Steven Sheldon; Mads Marquart", "MIT", "https://github.com/madsmtm/objc2", "Copyright (c) Steven Sheldon", "part of AccessKit"),
    ("hashbrown", "Amanieu d'Antras", "MIT", "https://github.com/rust-lang/hashbrown", "Copyright (c) 2016 Amanieu d'Antras", "part of AccessKit"),
    ("uuid", "The Rust Project Developers; Ashley Mannix; Christopher Armstrong; Dylan DPC; Hunar Roop Kahlon", "MIT", "https://github.com/uuid-rs/uuid",
     "Copyright (c) 2014 The Rust Project Developers\nCopyright (c) 2018 Ashley Mannix, Christopher Armstrong, Dylan DPC, Hunar Roop Kahlon", "part of AccessKit"),
    ("Rust standard library", "The Rust Project Contributors", "MIT", "https://github.com/rust-lang/rust", "Copyright (c) The Rust Project Contributors", "part of AccessKit"),
]


# Code of others that was written out again in our shaders and scripts: mark in the code, title, whose, licence, link, what was changed, about, notice (tools/build/notices).
# (two fresh readers found them on Nov 29 in shaders that were said to be all ours; the notices were read at the two places named: the CAS header of AMD's repository, and the copy of
# Hoskins' notice that goes with his code in pyssv's random.glsl, since shadertoy does not let a program read it)
WRITTEN_AGAIN = [
    (r"\b0?\.1031\b|\+ 33\.33\)", "Hash without Sine", "David Hoskins", "MIT", "https://www.shadertoy.com/view/4djSRW", "written out again in our shaders, in some under other names and with other numbers of results",
     "pseudo-random numbers in a shader", "hash_without_sine_MIT.txt"),
    (r"\(b \+ d \+ f \+ h\) \* w \+ e", "FidelityFX CAS", "Advanced Micro Devices, Inc.", "MIT", "https://github.com/GPUOpen-Effects/FidelityFX-CAS", "written out again in our shader, plain, with one weight, and our own light after it",
     "contrast-adaptive sharpening", "fidelityfx_cas_MIT.txt"),
]
# Formulas that are nobody's code: mark, what, whose, where they are published.
METHODS = [
    (r"52\.9829189", "Interleaved gradient noise", "Jorge Jimenez (Next Generation Post Processing in Call of Duty: Advanced Warfare, SIGGRAPH 2014)", "https://www.iryoku.com/next-generation-post-processing-in-call-of-duty-advanced-warfare/"),
    (r"Geomerics", "L1 fit: light from L0 and L1 that is never black", "Geomerics (Graham Hazel, Simplifying Spherical Harmonics for Lighting)", "https://community.arm.com/cfs-file/__key/telligent-evolution-components-attachments/01-2066-00-00-00-01-27-70/Simplifying_2D00_Spherical_2D00_Harmonics_2D00_for_2D00_Lighting.pdf"),
    (r"159733467[37]u", "Integer hash with constants that are in wide use", "no author known to us", "-"),
    (r"43758\.5453", "One-line noise, fract(sin(dot(p, k)) * 43758.5453), in wide use", "no author known to us", "-"),
]


def code_files(g):
    return [f for f in g.ships if Path(f).suffix in CODE]


def written_again(g):
    out = []
    for mark, title, who, lic, link, changed, about, notice in WRITTEN_AGAIN:
        fs = [f for f in code_files(g) if re.search(mark, read(g.dir / f))]
        if fs:
            out.append(Thing("Engine and libraries", title, who, lic, link, "2026-11-29", changed, {f: [] for f in fs}, about=about, more=dict(notice=notice)))
    return out


def methods(g):
    out = []
    for mark, what, who, link in METHODS:
        fs = [f for f in code_files(g) if re.search(mark, read(g.dir / f))]
        if fs:
            out.append((what, who, link, fs))
    return out


def engine(g):
    day, e = born("~/Library/Application Support/Godot/export_templates/4.7.2.stable/macos.zip", "2026-11-16"), engine_says()
    ver = re.match(r"[\d.]+", e["version"]).group(0)
    prog = {"app:Contents/MacOS/" + g.name: []}
    out = [Thing("Engine and libraries", "Godot Engine " + ver, "Godot Engine contributors; Juan Linietsky; Ariel Manzur", "MIT", "https://godotengine.org/license", day, "not changed; the official export template",
                 dict(prog, **{"app:Contents/" + n: [] for n in ("Info.plist", "PkgInfo", "Resources/PrivacyInfo.xcprivacy")}), about="with %d parts by others, listed below" % (len(e["components"]) - 1))]
    out += [Thing("Engine and libraries", n, who, lic, link, day, "not changed; built into the engine's program", dict(prog), about=what) for n, who, lic, link, notice, what in INSIDE]
    out += written_again(g)
    if not g.icon:
        out.append(Thing("Engine and libraries", "Godot Engine logo", "Andrea Calabró", "CC BY 4.0", "https://github.com/godotengine/godot/blob/master/misc/logo/LICENSE.txt", day, "not changed",
                         {"app:Contents/Resources/icon.icns": []}, about="the app has no icon of its own yet, so the export template's stands in"))
    return out


def marks(g):
    """The logo of Every (design/every/, as it came): not a free work, and nothing else goes by its licence."""
    fs = [f for f in g.list if (re.search(r"(^|[/_-])every([._-]|$)", f.lower()) or f == "icon/boot.png") and Path(f).suffix not in CODE]
    done = "not changed in its shape; turned into a picture for the engine (tools/ui/logo.gd)" + ("; the first picture of a start (boot.png) has its letters before the script E is drawn" if "icon/boot.png" in fs else "")
    return [Thing("Marks", "Logo of Every", "Every", MARK, terms(MARK)[0], "2026-11-29", done, {f: [] for f in fs}, more=dict(order="used by order of Ryan, who works for Every"))] if fs else []


def type_(g):
    from fontTools.ttLib import TTFont
    fs = [f for f in g.ships if Path(f).suffix in (".ttf", ".otf")]
    by = defaultdict(list)
    for f in fs:
        n = TTFont(g.dir / f)["name"]
        m = re.match(r"Copyright ([\d-]+) (.+?) \((https?://[^)]+)\)", n.getDebugName(0) or "")
        if m and "Open Font License" in (n.getDebugName(13) or ""):
            by[m.group(2), m.group(3), re.match(r"Version ([\d.]+)", n.getDebugName(5)).group(1), m.group(1)].append(f)
    return [Thing("Type", "DINish", who, "SIL OFL 1.1", link, born(ROOT / "assets_src/fonts", "2026-11-25"), "not changed; set on the game's pages, drawn on its signs and on the tab of the beanie",
                  {f: [] for f in v + [x for x in g.ships if x.endswith("DINish-OFL.txt")]}, about="version %s, by Bert Driehuis and others" % ver, more=dict(years=years)) for (who, link, ver, years), v in by.items() if "dinish" in link.lower()]


def sounds(g):
    days = dict(re.findall(r"^\| `([^`]+)` \|.*\| (\d{4}-\d\d-\d\d) \|$", read(ROOT / "research/sources_sound.md"), re.M))
    by, out = defaultdict(list), []
    for f in load(g.dir / "audio/sfx_manifest.json")["files"]:
        if f["file"].replace("res://", "") in g.ships:                           # (what nobody plays stays out of the pack: export_presets.cfg)
            by[f["source_id"]].append(f)
    for sid, fs in by.items():
        f, who = fs[0], person(fs[0]["author"])
        title = re.sub(r"^File:", "", f["source_title"])
        title = re.sub(r" by %s$" % re.escape(who), "", title)
        kinds = {x["kind"] for x in fs}
        how = ["cut, high-passed"] + (["faded"] if "oneshot" in kinds else []) + (["looped"] if kinds - {"oneshot"} else []) + ["levelled"]
        out.append(Thing("Sound effects" if "/sfx/" in f["file"] else "Ambience", title, who, canon(f["licence"]), f["source_url"], days.get(sid, ""), ", ".join(how),
                         {x["file"].replace("res://", ""): [] for x in fs}, note="as its uploader marked it" if f["licence"].startswith("Public Domain Mark") else "",
                         more=dict(id=sid, skating=any(x["skating"] for x in fs), lossless=[x["file"].replace("res://", "") for x in fs if x["source_lossless"] and sid.startswith("fs_")])))
    return out


def room_files(g):
    p = g.dir / "audio/room_manifest.json"
    return load(p)["files"] if p.exists() else []


def rooms(g):
    """The places whose rooms the game has: one row for each, with everything that was run through it."""
    p, out = g.dir / "audio/room_manifest.json", []
    by = defaultdict(list)
    for q in load(p)["places"] if p.exists() else []:
        by[q["source_id"]].append(q)
    for sid, qs in by.items():
        q = qs[0]
        kinds = {x["kind"] for x in qs}
        out.append(Thing("Rooms", q["title"], person(q["author"]), canon(q["licence"]), q["page"], q["taken"],
                         "the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: " + "; ".join("%s (%s)" % (x["kind"], x["why"]) for x in qs),
                         {f["file"].replace("res://", ""): [] for f in room_files(g) if f["room"] in kinds}))
    return out


def music(g, assets):
    out = []
    for t in load(g.dir / "audio/music_manifest.json")["tracks"]:
        lic, m = canon(t["licence"]), re.search(r"\((.*)\)", t["licence"])
        note = m.group(1) if m else ""
        if note.startswith("BY-SA") and "SA" not in lic:
            note = "share-alike on the artist's other page: " + note
        out.append(Thing("Music", t["title"], t["artist"], lic, t["page"], assets.get(t["page"], [""] * 6)[5], "coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness%s" % (
            ", from %g s" % t["from"] if t["from"] else ""), {t["file"].replace("res://", ""): []}, about="from %s, %s" % (t["album"], t["year"]), note=note,
            more=dict(album=t["album"], year=t["year"], flag=t["share_alike"])))
    return out


def asset_rows():
    out = {}
    for l in read(ROOT / "research/sources_assets.md").splitlines():
        if re.match(r"\| (textures|models|hdri|music)/", l):
            out.setdefault(cells(l)[4], cells(l))
    return out


def art(g, assets):
    md, by = read(ROOT / "research/sources_art.md"), {}
    tree = re.search(r'"([^"]+), (Open Research Content Archive \(ORCA\))", (\w+ \d{4})', md)
    for l in md.splitlines():
        c = cells(l)
        if l.startswith("| ") and len(c) == 6 and c[3].startswith("http"):
            by.setdefault((c[3], canon(c[2])), []).append(c)
    out = []
    for (link, lic), rs in by.items():
        a = assets.get(link)
        files = {}
        for c in rs:
            for p in c[5].split(", "):
                files.update({f: [] for f in fnmatch.filter(g.ships, "art/" + p)})
        who = next((c[1] for c in rs if c[1] != "ambientCG"), a[2] if a else rs[0][1])
        done = ", ".join(dict.fromkeys(c[4] for c in rs))
        kind = a[0].split("/")[0] if a else "textures"
        if "polyhaven.com" in link:
            title, about = link.rsplit("/", 1)[1], "Poly Haven"
        elif "ambientcg.com" in link:
            title, about = link.rsplit("=", 1)[1], "ambientCG"
            who = a[2] if a else who
        elif "orca" in link and tree:
            title, about = tree.group(1), "%s, %s: the lime tree" % (tree.group(2), tree.group(3))
        else:
            title, about = re.match(r"Model: (.*?)(?: \(|$)", a[1]).group(1) if a else rs[0][0], "Sketchfab, by way of Objaverse"
        if files and all("trees_far" in f for f in files):
            done += "; only as pictures of far trees"
        out.append(Thing({"models": "Trees, plants and fittings", "textures": "Surfaces", "hdri": "Skies"}[kind], title, who, lic, link, a[5] if a else "", done, files, about=about,
                         more=dict(objaverse="sketchfab.com" in link)))
    return out


def skater(g):
    """research/sources_characters.md, "What the hero is made of"."""
    S, C, H = "Skater", "char/hero/", "char/hero/hero.glb"
    HH = {f: [] for f in (H, C + "hero_bare.scn") if f == H or (g.dir / f).exists()}        # (the same figure without the materials of its file: tools/art/gd/bare.gd)
    tex = lambda n: {C + "hero_%s" % x: [] for x in (n + "_albedo.jpg", n + "_normal.png", n + "_orm.jpg")}
    src = ROOT / "assets_src/characters"
    day = lambda p: born(src / p, "2026-11-25")
    return [
        Thing(S, "Microsoft Rocketbox avatar library: Male_Adult_04", "Microsoft", "MIT", "https://github.com/microsoft/Microsoft-Rocketbox", day("rocketbox/Male_Adult_04"),
              "head only: neck reshaped, hair drawn in, shading added, 13 shapes of the face made from its FACS shapes", dict(HH, **tex("Head")), about="head, face, eyes; Mar Gonzalez-Franco et al.", more=dict(part="Head")),
        Thing(S, "MakeHuman, by way of MPFB 2.0.18", "MakeHuman team", "CC0 1.0", "https://static.makehumancommunity.org/mpfb.html", "2026-11-25",
              "made with the tool; arms, hands, shoulders, waist and ankles kept; the clothes were draped on it", dict(dict(HH, **{C + "cloth.bin": []}), **tex("Skin")), about="body; the tool itself is GPL and does not ship"),
        Thing(S, "young_african_male", "Data Collection AB; Joel Palmius; Jonas Hauquier", "CC0 1.0", "https://files2.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip",
              day("mh_data/skins/young_african_male"), "colour detail of arms and hands; repainted", dict(HH, **{C + "hero_Skin_albedo.jpg": []}), about="MakeHuman system assets"),
        Thing(S, "mindfront_skin_male_african_middleage", "Mindfront", "CC0 1.0", "http://www.makehumancommunity.org/node/526", day("mh_data/skins/mindfront_skin_male_african_middleage"),
              "bumps of the skin of arms and hands; repainted", dict(HH, **{C + "hero_Skin_normal.png": []}), about="MakeHuman community, pack skins02"),
        Thing(S, "High Poly Grey Beanie", "arkify", "CC BY 4.0", "https://sketchfab.com/3d-models/71b55cf7cb4c48f29e170b95b7e7bce0", day("objaverse/beanie_grey_arkify"),
              "scan of 1.2 million triangles baked on to 2,599, fitted, recoloured, its label removed", dict(HH, **tex("Beanie")), about="Sketchfab, by way of Objaverse", more=dict(objaverse=True, part="Beanie")),
        Thing(S, "Ecco Long Lace", "inciprocal.com", "CC BY 4.0", "https://sketchfab.com/3d-models/3f35498630084bcf83add23a2fec3063", day("objaverse/shoe_ecco_inciprocal"),
              "scan reduced to 2,600 triangles a shoe, fitted, recoloured black, its maker's marks painted out", dict(dict(HH, **{C + "cloth.bin": []}), **tex("Shoes")), about="shoes; Sketchfab, by way of Objaverse", more=dict(objaverse=True, part="Shoes")),
    ]


def others(g):
    """Who looks on (tools/art/people.py says who and what they do)."""
    f = "art/props/people.res"
    if not (g.dir / f).exists():
        return []
    t = read(ROOT / "tools/art/people.py")
    who = sorted(set(re.findall(r'"who": "(\w+)"', t)))
    does = sorted(set(re.findall(r'"(?:does|glad)": "(\w+)"', t)))
    src, day = ROOT / "assets_src", lambda p: born(ROOT / "assets_src" / p, "2026-11-25")
    return [Thing("Skater", "Microsoft Rocketbox avatar library: %d avatars" % len(who), "Microsoft", "MIT", "https://github.com/microsoft/Microsoft-Rocketbox", day("characters/rocketbox/" + who[0]),
                  "colours toned down, prints taken off the clothes, pictures reduced", {f: who}, about="other people; Mar Gonzalez-Franco et al.", more=dict(part="Other people")),
            Thing("Skater", "Microsoft Rocketbox avatar library: %d animations" % len(does), "Microsoft", "MIT", "https://github.com/microsoft/Microsoft-Rocketbox", day("mocap/rocketbox_fbx"),
                  "cut, fitted to the figures, made to loop", {f: does}, about="what other people do", more=dict(part="What they do"))]


AFOOT = "src/game/afoot.gd"


def motion(g):
    films, byfilm, out = load(ROOT / "research/track/open_sources.json"), {}, []
    collected = re.search(r"Collected (\d{4}-\d\d-\d\d)", read(ROOT / "refs/clips/README.md"))
    for name, c in load(g.dir / "anim/clips.json")["clips"].items():
        src = load(ROOT / "research/track" / (c["segment"] + ".json"))["source"]
        cr = src["credit"]
        parts = Path(src["file"]).parts
        day = films.get(parts[3], {}).get("retrieved", "") if parts[2] == "open" else collected.group(1) if collected else ""
        t = byfilm.setdefault((cr["title"], cr["author"], canon(cr["licence"]), cr["page"]), dict(day=day, clips=[], burst="burst" in src["file"], mirrored=[]))
        t["clips"].append(name)
        t["mirrored"].append(bool(c["mirrored"]))
    for (title, who, lic, page), t in byfilm.items():
        out.append(Thing("Motion", title, who, lic, page, t["day"], "motion tracked from the film%s; cleaned, put on our skater%s" % (" (a burst of photographs)" if t["burst"] else "", ", mirrored" if all(t["mirrored"]) else ", partly mirrored" if any(t["mirrored"]) else ""),
                         {"anim/clips.json": t["clips"]}, about="Wikimedia Commons" if "wikimedia" in page else "Internet Archive"))
    known = load(ROOT / "tools/char/hero/real_poses.json")
    poses = list(dict.fromkeys(known[n]["clip"] for n in re.findall(r"""\breal\(["'](\w+)["']\)""", read(ROOT / "tools/char/hero/compose.py")) if n in known))
    names = [n for n in dict.fromkeys(c["name"].removesuffix("_m") for c in load(g.dir / "anim/getups.json")["clips"]) if re.match(r"\d+_\d+$", n)]
    out.append(Thing("Motion", "CMU Graphics Lab Motion Capture Database", "Carnegie Mellon University; Bruce Hahne", "CMU mocap terms", "https://mocap.cs.cmu.edu", born(ROOT / "assets_src/mocap/cmu_bvh", "2026-11-25"),
                     "cut to one stride and to how he stands, put on our skater and on the floor; poses out of two clips shape the shirt", {**({"anim/getups.json": names} if names else {}), "anim/run.json": [c["clip"] for c in load(g.dir / "anim/run.json")["clips"]], "char/hero/hero.glb": poses},
                     about="BVH conversion by Bruce Hahne, cgspeed, from https://github.com/una-dinosauria/cmu-mocap"))
    if "100STYLE" in read(g.dir / AFOOT):                                        # (tools/falls/legs.py; the two sets are in research/mocap.md)
        for title, who, link, shelf in (("100STYLE", "Ian Mason; Sebastian Starke; Taku Komura", "https://zenodo.org/records/8127870", "100style_bvh"),
                                        ("Langsames Gehen", "TH Koeln", "https://mocap.web.th-koeln.de", "koeln_bvh")):
            out.append(Thing("Motion", title, who, "CC BY 4.0", link, born(ROOT / "assets_src/mocap" / shelf, "2026-11-25"), "measured: how far along a foot is in a step, in the middle of many steps, as numbers in the code; none of the motion itself is in the game",
                             {AFOOT: ["a step of walking"]}, about="captured motion", more=dict(measured=True)))
    return out


def collections(things):
    """Datasets that some of it was taken through. The things themselves are under their own licences and in their own rows."""
    fsd = [f for t in things for f in t.more.get("lossless", [])]
    obj = sorted({f for t in things if t.more.get("objaverse") for f in t.files})
    day = lambda k: next(iter(sorted({t.taken for t in things if t.more.get(k)})), "")
    S, out = "Collections some of it was taken through", []
    if fsd:
        out.append(Thing(S, "FSD50K: an Open Dataset of Human-Labeled Sound Events", "Eduardo Fonseca; Xavier Favory; Jordi Pons; Frederic Font; Xavier Serra", "CC BY 4.0", "https://huggingface.co/datasets/Fhrozen/FSD50k",
                         day("lossless"), "single recordings taken out of it, see their own rows", {f: [] for f in fsd}, about="lossless copies of Freesound recordings; https://arxiv.org/abs/2010.00475"))
    if obj:
        out.append(Thing(S, "Objaverse 1.0", "Matt Deitke et al.", "ODC-By 1.0", "https://huggingface.co/datasets/allenai/objaverse", day("objaverse"),
                         "single models taken out of it, see their own rows", {f: [] for f in obj}, about="mirror of Sketchfab models, each under its author's licence; https://arxiv.org/abs/2212.08051"))
    return out


def everything(g):
    assets = asset_rows()
    out = engine(g) + type_(g) + marks(g) + sounds(g) + rooms(g) + music(g, assets) + art(g, assets) + skater(g) + others(g) + motion(g)
    return out + collections(out)


# ------------------------------------------------------------------------------------------------ SOURCES.md

def own_rows(g):
    """OWN with its patterns written out, and the files nobody has accounted for left to unlisted()."""
    out = []
    for sec, what, tools, pats in OWN:
        files = [f for p in pats for f in fnmatch.filter(g.list, p)]
        if files:
            out.append((sec, what, tools, files))
    return out


def unlisted(g, things):
    known = {f for t in things for f in t.ships} | {f for *_, fs in own_rows(g) for f in fs}
    return [f for f in g.list if Path(f).suffix not in CODE and f not in known]


def packages():
    """The Python packages of .venv with the licence and the page each states."""
    out = []
    for d in importlib.metadata.distributions(path=[str(next((ROOT / ".venv/lib").glob("python3*")) / "site-packages")]):
        m = d.metadata
        classes = [c.split(" :: ")[-1] for c in m.get_all("Classifier") or [] if c.startswith("License ::") and not c.endswith("OSI Approved")]
        text = (m.get("License") or "").strip().splitlines()
        lic = m.get("License-Expression") or ", ".join(classes) or (text[0] if text and len(text[0]) < 60 else "")
        urls = dict(x.split(", ", 1) for x in m.get_all("Project-URL") or [] if ", " in x)
        low = {k.lower(): v for k, v in urls.items()}
        link = next((low[k] for k in ("homepage", "home", "home page", "repository", "source", "source code", "github", "documentation") if k in low), m.get("Home-page") or "https://pypi.org/project/%s/" % m["Name"])
        out.append(("%s %s" % (m["Name"], d.version), lic, link))
    return sorted(set(out), key=lambda r: r[0].lower())


def blender():
    """The version of the Blender that is installed; 5.3.0 is what made the files of 2026-11-25."""
    m = re.search(r"<key>CFBundleShortVersionString</key>\s*<string>([\d.]+)</string>", read("/Applications/Blender.app/Contents/Info.plist"))
    return m.group(1) if m else "5.3.0"


HF, MMPOSE = "https://huggingface.co/", "https://github.com/open-mmlab/mmpose/tree/main/projects/rtmpose"
TOOLS = [                                                                        # what, licence, link, what for
    ("Godot editor", "MIT", "https://godotengine.org/license", "building and testing the game"),
    ("Blender %s, with its Cycles and Open Image Denoise" % blender(), "GPL 3 or later (Open Image Denoise: Apache 2.0)", "https://www.blender.org/about/license", "shapes, baking of light, cloth, pictures of models"),
    ("MPFB 2.0.18 (MakeHuman for Blender)", "GPL 3 or later (its data and what it makes: CC0)", "https://extensions.blender.org/add-ons/mpfb/", "the body under the clothes"),
    ("Python 3.11", "PSF License Version 2", "https://docs.python.org/3/license.html", "every script in tools/"),
    ("FFmpeg", "GPL 3 or later", "https://ffmpeg.org/", "reading films and songs, coding sounds, measuring loudness"),
    ("whisper.cpp", "MIT", "https://github.com/ggml-org/whisper.cpp", "listening for words in songs and speech in recordings"),
    ("llama.cpp", "MIT", "https://github.com/ggml-org/llama.cpp", "running the listening model that was tried and lost"),
]
TRIED = "tried for tracking, not kept"
MODELS = [
    ("RTMW-x 384x288 (OpenMMLab)", "Apache 2.0", MMPOSE, "key points in films of skating"),
    ("RTMPose-x, Halpe 26 (OpenMMLab)", "Apache 2.0", MMPOSE, "key points in films of skating"),
    ("RTMW3D-x", "Apache 2.0", HF + "Soykaf/RTMW3D-x", "key points in films of skating"),
    ("MotionBERT", "Apache 2.0", HF + "walterzhu/MotionBERT", "depth of the key points"),
    ("RT-DETRv2 R101", "Apache 2.0", HF + "PekingU/rtdetr_v2_r101vd", "finding the rider"),
    ("SAM 2.1, large", "Apache 2.0", HF + "facebook/sam2.1-hiera-large", "outlines of riders and boards"),
    ("GeoCalib", "code Apache 2.0, weights CC BY 4.0", "https://github.com/cvg/GeoCalib", "tilt and focal length of the cameras"),
    ("ViTPose++ huge", "Apache 2.0", HF + "usyd-community/vitpose-plus-huge", TRIED),
    ("YOLOX-x (OpenMMLab)", "Apache 2.0", MMPOSE, TRIED),
    ("MediaPipe Pose Landmarker, heavy", "Apache 2.0", HF + "litert-community/MediaPipe-PoseLandmarker-Heavy", TRIED),
    ("MoGe-2 ViT-L, normal", "MIT", HF + "Ruicheng/moge-2-vitl-normal", TRIED),
    ("SAM 2.1, base plus", "Apache 2.0", HF + "facebook/sam2.1-hiera-base-plus", TRIED),
    ("Whisper large-v3-turbo, as whisper.cpp reads it", "MIT", HF + "ggerganov/whisper.cpp", "listening for words in songs and speech in recordings"),
]
COMMONS = "https://commons.wikimedia.org/wiki/File:"
PHOTOS = {                                                                       # author, page: found on Wikimedia Commons by the titles in refs/README.md on 2026-11-25
    "01.jpg": ("zombieite", COMMONS + "Brooklyn_banks_(3780954682).jpg"),
    "02.jpg": ("Rasmus Zwickson", COMMONS + "Skateboarder_at_Brooklyn_Banks_(4102229227).jpg"),
    "03.jpg": ("Garry Knight", COMMONS + "Modern_Quartet_-_Southbank_skatepark,_Southbank_Centre,_2011-03-25_(photo_by_Garry_Knight).jpg"),
    "04.jpg": ("Cacophony", COMMONS + "BurnsideSkatePark.jpg"),
    "05.jpg": ("Wil540 art", COMMONS + "Boardslide_in_an_orange_shirt_at_Far_Rockaway_Skatepark_-_2019.jpg"),
    "06.jpg": ("Peter Kaminski", COMMONS + "Bump_Bump_Bump_-_Flickr_-_Peter_Kaminski.jpg"),
    "07.jpg": ("Waterfelt", COMMONS + "Upper_Brooklyn_Banks_in_2023.jpg"),
    "08.jpg": ("Elliott Brown", COMMONS + "The_South_Bank,_London_-_Queen_Elizabeth_Hall_-_Undercroft_graffiti.jpg"),
}


def md_tables(md, heading):
    """Rows of the first table below a heading."""
    part = md.split(heading, 1)[1] if heading in md else ""
    rows, seen = [], False
    for l in part.splitlines():
        if l.startswith("|"):
            seen = True
            rows.append(cells(l))
        elif seen:
            break
    return rows[2:]


def songs_to_mind(things):
    """What the music desk said to be careful of, for songs that ship."""
    md, out = read(ROOT / "research/music.md"), []
    for part in re.split(r"^### ", md, flags=re.M)[1:]:
        m = re.match(r'\d+\. (.+?), "(.+?)" \(', part)
        t = next((t for t in things if t.section == "Music" and m and t.title == cell(m.group(2))), None)
        grade, care = re.search(r"check grade (\w)", part), re.search(r"^- Caution: (.*)$", part, re.M)
        said = " ".join(s for s in re.split(r"(?<=[.:]) (?=[A-Z])", care.group(1) if care else "") if re.search(r"licen[cs]e|rights|CC BY|BY-NC|sampled|[Ww]rite to", s, re.I) and not s.endswith("was found."))
        if t and (said or grade and grade.group(1) != "A"):
            out.append("“%s” by %s (check grade %s). %s" % (t.title, t.author, grade.group(1) if grade else "?", said))
    return out


NOBODY = re.compile(r"^\W*$|unknown|no creator|not given|not recorded|anonymous", re.I)


def to_settle(g, things):
    out = []
    for f in unlisted(g, things):
        out.append("**`%s` ships and nothing says where it is from.**" % f)
    for t in things:
        if t.licence not in LICENCES:
            out.append("**“%s” is in %s under “%s”, which is %s.** Take it out." % (t.title, ", ".join("`%s`" % p for p in t.ships), t.licence, UNKNOWN[1].strip("*")))
        if NOBODY.search(t.author):
            out.append("**No author is recorded** for “%s” (%s, %s), which is in %s. Its page names none%s. Find out, or take it out." % (
                t.title, t.licence, t.link, ", ".join("`%s`%s" % (p, " (%s)" % ", ".join(v) if v else "") for p, v in t.ships.items()),
                "; it was uploaded by %s (%s), who need not have made it" % tuple(UPLOADED[t.link].split(", ")) if t.link in UPLOADED else ""))
        if not t.taken or not t.files and not t.ships:
            out.append("**%s**: no day, or no file." % t.title)
    if not g.icon:
        out.append("**The app has no icon of its own** and carries the engine's mark: borrowed (CC BY 4.0) and a placeholder.")
    for t in things:
        if t.section == "Music" and not t.alike and t.more["flag"]:
            out.append("“%s” by %s: %s on the page it was taken from, %s. A CC licence given once is not withdrawn, so it ships under %s; whoever wants no doubt in a film of the game leaves it out." % (t.title, t.author, t.licence, t.note, t.licence))
    out += songs_to_mind(things)
    pdm = [t for t in things if t.licence == "Public Domain Mark 1.0"]
    if pdm:
        out.append("%d recordings ship on the word of whoever uploaded them (Public Domain Mark: a label, not a licence). %d of them are field recordings of radio aporee, uploaded by the people named." % (len(pdm), sum("aporee" in t.link for t in pdm)))
    out.append("Share-alike films: what was tracked from them is offered under the licence of the film (see Share-alike). Whether following a body in a film makes an adaptation of it at all is not settled in law; this is the careful reading.")
    return out


BORROWED = "| Source | Author | Licence | Link | Taken | What was changed | Ships as |\n|---|---|---|---|---|---|---|"
SECTIONS = ["Engine and libraries", "Type", "Marks", "Sound effects", "Rooms", "Ambience", "Music", "Trees, plants and fittings", "Surfaces", "Skies", "Skater", "Motion", "Collections some of it was taken through"]
INTRO = {
    "Marks": "The logo belongs to Every. It is no free asset: it stands here because Ryan, who works for Every, has ordered it, and may not be taken from here. As it came: `design/every/` (two pictures and an SVG).",
    "Sound effects": "One row for each recording. Every file was cut, high-passed, faded or looped, and levelled; the exact span and the steps are in `game/audio/sfx_manifest.json`. Nothing comes from `refs/clips`, from a game or from a generator.",
    "Rooms": "Impulse responses that were recorded in real places. What ships is what those places give back of the recordings above (`game/audio/room_manifest.json` says for every file of which; `tools/audio/rooms.py`).",
    "Ambience": "Beds for the place: water, wind, birds, trains, people. Made the same way.",
    "Music": "Nothing is cut or mixed. Songs play as the game's radio. A film with a song in it is another matter: see Share-alike.",
    "Trees, plants and fittings": "What was done to each is in the row; the desk's own record is `research/sources_art.md`.",
    "Surfaces": "Photographed surfaces, recoloured and packed for the engine.",
    "Skies": "The light of the place was baked under these two skies.",
    "Skater": "The skater's model holds all of these; its loose pictures are the ones inside it.",
    "Motion": "Segments of openly licensed film, followed joint by joint (`research/track`). `anim/clips.json` (names) says which clips came of which film. No segment of any other film is in the game. How he gets up after a fall was set by hand after one that has no open licence (our own part, below), and no segment of it is in the game.",
    "Collections some of it was taken through": "Each thing taken through them is under its own licence, in its own row above.",
}


def sources_md(g, things):
    out = ["# Sources", "",
           "Everything in the game that somebody else made, and everything that is our own, file by file.", "",
           "Written by `tools/build/sources.py` from the desks' records; do not edit by hand. `tools/build/test_sources.py` reads the records again and fails when a shipped file is missing here, "
           "when a row says something else than its record, or when anything may not ship. File names are relative to `game/`; `app:` is the built app.", ""]
    rows = own_rows(g)
    listed = [f for f in g.ships if Path(f).suffix not in CODE]
    with_b = {f for t in things for f in t.files}
    kinds = Counter(CODE[Path(f).suffix] for f in g.ships if Path(f).suffix in CODE)
    out += ["## At a glance", "", "%d files ship. %s were written here and need no row of their own (what is borrowed in them has one, under Engine and libraries). Of the other %d, %d have something borrowed in them and %d are wholly our own%s." % (
        len(g.ships), ", ".join("%d %s" % (n, k) for k, n in sorted(kinds.items())), len(listed), len(with_b & set(listed)), len([f for f in listed if f not in with_b and f not in unlisted(g, things)]),
        "; **%d are not accounted for**" % len(unlisted(g, things)) if unlisted(g, things) else ""), "",
        "| Licence of what is borrowed | Things | Files it is in | What it asks |", "|---|---|---|---|"]
    n, fs = Counter(), defaultdict(set)
    for t in things:
        if not t.section.startswith("Collections"):
            n[t.licence] += 1
            fs[t.licence] |= set(t.files)
    for l, k in n.most_common():
        out.append("| [%s](%s) | %d | %s | %s |" % (l, terms(l)[0], k, len(fs[l]) or "the program", terms(l)[1]))
    out += ["", ("" if n.keys() - LICENCES.keys() else "The logo of Every is not free (see Marks). Nothing else here is non-commercial, forbids changes, or is of unknown licence. " if MARK in n else "Nothing here is non-commercial, forbids changes, or is of unknown licence. ") + "A file made of several things is counted once for each licence.", ""]
    sa = [t for t in things if t.alike]
    out += ["## Share-alike", "", "These ask that what is made from them stays under the same licence. The songs stay as they are, only coded again. A film with one of these songs under it counts as made from it, so it would have to be under the same licence "
            "(`research/music.md`): films of the game have to use other songs. What was tracked from these films, the clips named here, is offered under the licence of its film; the rest of the game is only kept beside it.", ""]
    for t in sa:
        out.append("- “%s” by %s, %s: %s" % (t.title, t.author, t.licence, "the song" if t.section == "Music" else "%s in `anim/clips.json`" % clips(t)))
    for t in things:
        if t.section == "Music" and not t.alike and t.more["flag"]:
            out.append("- “%s” by %s is taken under %s; the artist's other page has it under share-alike" % (t.title, t.author, t.licence))
    out += ["", "## To settle", ""] + ["- " + x for x in to_settle(g, things)] + [""]
    for s in SECTIONS:
        ts = [t for t in things if t.section == s]
        if not ts:
            continue
        out += ["## " + s, ""] + ([INTRO[s], ""] if s in INTRO else []) + [BORROWED] + [t.row() for t in ts] + [""]
        if s == SECTIONS[0]:
            e = engine_says()
            out += ["Parts by others inside the engine, as the engine lists them (`tools/build/licences.gd`); their notices are in `game/LICENSES.txt`:", "", "| Part | Copyright | Terms |", "|---|---|---|"]
            out += ["| %s | %s | %s |" % (cell(c["name"]), cell("; ".join(x for p in c["parts"] for x in p["copyright"])), cell(", ".join(dict.fromkeys(p["license"] for p in c["parts"])))) for c in e["components"][1:]] + [""]
    out += ["# Our own work", "", "Made by scripts in `tools/`, or by hand and kept in git.", ""]
    for s in dict.fromkeys(r[0] for r in rows):
        out += ["## " + s, "", "| What | Made by | Ships as |", "|---|---|---|"]
        for sec, what, tools, files in rows:
            if sec == s:
                out.append("| %s | %s | %s |" % (cell(what), ", ".join("`%s`" % t for t in tools) if tools else "by hand", ", ".join("`%s`" % f for f in files)))
        out.append("")
    out += ["## Code", "", "%s, written for this game; none carries a notice of somebody else's. What was written out again of others in them has rows under Engine and libraries; formulas stand under Methods." % ", ".join("%d %s" % (n, k) for k, n in sorted(kinds.items())), ""]
    ms = methods(g)
    if ms:
        out += ["## Methods", "", "Formulas that are nobody's code, and where they are published.", "", "| What | Whose | Link | In |", "|---|---|---|---|"]
        out += ["| %s | %s | %s | %s |" % (cell(a), cell(b), c, ", ".join("`%s`" % f for f in fs)) for a, b, c, fs in ms] + [""]
    out += ["# Not in the game", "", "## Tools it was made and tested with", "", "| What | Licence | Link | Used for |", "|---|---|---|---|"]
    out += ["| %s | %s | %s | %s |" % tuple(map(cell, r)) for r in TOOLS] + ["", "## Models that measured things", "", "Weights only ran on this Mac; nothing of them ships.", "", "| What | Licence | Link | Used for |", "|---|---|---|---|"]
    out += ["| %s | %s | %s | %s |" % tuple(map(cell, r)) for r in MODELS]
    out += ["| %s | %s | %s | listening to sounds |" % tuple(map(cell, r[:3])) for r in md_tables(read(ROOT / "research/sources_sound.md"), "## Licences of the listening models")]
    out += ["", "## Python packages", "", "| What | Licence | Link |", "|---|---|---|"] + ["| %s | %s | %s |" % tuple(map(cell, r)) for r in packages()]
    out += ["", "## Motion and models looked at and kept aside", "", "`research/sources_assets.md`, `research/sources_characters.md`, `research/mocap.md` and `research/sources_sound.md` list every other download in `assets_src/` with its licence. None of it ships.", ""]
    out += ["## References", "", "Looked at, measured or compared with. Nothing of them ships: `test_sources.py` compares every shipped file with every file in `refs/`.", "", "| Photograph | What it shows | Author | Licence | Link |", "|---|---|---|---|---|"]
    for f, what, said in md_tables(read(ROOT / "refs/README.md"), "# Reference photos"):
        who, page = PHOTOS.get(f, ("", ""))
        out.append("| `refs/%s` %s | %s | %s | %s | %s |" % (f, cell(re.match(r'"[^"]*"', said).group(0)), cell(what), who, canon(said.rsplit(", ", 1)[1]), page))
    used = {Path(load(ROOT / "research/track" / (c["segment"] + ".json"))["source"]["file"]).as_posix() for c in load(g.dir / "anim/clips.json")["clips"].values()}
    out += ["", "Films and games that were measured or compared with (`refs/clips/README.md`):", "", "| Film for study | What it is | Source and licence |", "|---|---|---|"]
    for r in md_tables(read(ROOT / "refs/clips/README.md"), "# Comparison"):
        f = r[0].strip("`")
        if "refs/clips/" + f not in used:
            out.append("| `refs/clips/%s` | %s | %s |" % (f, cell(r[2]), cell(r[3])))
    out += ["", "Openly licensed films that were tracked, or collected to be, and are not in the game (`research/track/open_sources.json`):", "", "| Film | Author | Licence | Link | Taken |", "|---|---|---|---|---|"]
    ships = {t.link for t in things}
    for f in load(ROOT / "research/track/open_sources.json").values():
        if f["page"] not in ships:
            lic = canon(f["licence"]) if not "/" in f["licence"] else by_link(f["licence_url"])
            out.append("| %s | %s | %s | %s | %s |" % (cell(re.sub(r"^File:", "", f["title"])), cell(person(f["author"])), cell(lic) + (" (share-alike)" if "SA" in lic else ""), f["page"], f.get("retrieved", "")))
    out += ["", "`refs/clips/style-notes` are notes on how films are skated and shot, by a model (gemini-4-hydrogen, an online service) that was asked to watch them. No film was kept:", ""]
    for p in sorted((ROOT / "refs/clips/style-notes").glob("*.md")):
        out.append("- `%s`: %s" % (p.name, ", ".join(re.findall(r"Source video: (https?://\S+)", read(p)))))
    return "\n".join(out) + "\n"


# ------------------------------------------------------------------------------------------------ the page in the game

W = 104                                                                          # the page has room for 105 characters a line


def wrap(text, first="", rest=None):
    return textwrap.wrap(re.sub(r"\s+", " ", text), W, initial_indent=first, subsequent_indent=first if rest is None else rest, break_long_words=False, break_on_hyphens=False)


def pack(label, items, first="", rest="    ", sep=", "):
    """"label item, item, item" over lines of which none breaks an item in two, unless the item is longer than a line."""
    out, cur = [], first + label
    for i, it in enumerate(items):
        it = re.sub(r"\s+", " ", it) + (sep.rstrip() if i < len(items) - 1 else "")
        if len(cur) + 1 + len(it) <= W or not cur.strip():
            cur += (" " if cur.strip() else "") + it
        elif len(rest) + len(it) <= W:
            out.append(cur)
            cur = rest + it
        else:
            more = textwrap.wrap(cur + " " + it, W, subsequent_indent=rest, break_long_words=False, break_on_hyphens=False, drop_whitespace=True)
            out, cur = out + more[:-1], more[-1]
    return out + [cur]


def locator(t):
    """Where it is, short enough for a line."""
    l = t.link
    m = re.search(r"freesound\.org/people/[^/]+/sounds/(\d+)", l)
    if m:
        return m.group(1)
    if "commons.wikimedia.org" in l:
        return "Wikimedia Commons"
    m = re.match(r"https?://(freemusicarchive\.org/music/[^/]+)/", l)
    return m.group(1) if m else re.sub(r"^https?://(www\.)?", "", l).rstrip("/")


def clips(t):
    """Which clips were tracked from a film: "clips push, manual"."""
    c = sum(t.ships.values(), [])
    return "clip%s %s" % ("s" if len(c) > 1 else "", ", ".join(c))


def by_licence(ts):
    d = defaultdict(list)
    for t in ts:
        d[t.licence].append(t)
    order = lambda l: ("SA" in l, not l.startswith("CC BY"), [-float(x) for x in re.findall(r"\d\.\d", l)], l)
    return sorted(d.items(), key=lambda x: order(x[0]))


def named(t):
    return nobody(t) or "by " + t.author.replace("; ", ", ")


def nobody(t):
    """Of a thing whose page names no author: that, and who put it there."""
    up = UPLOADED.get(t.link, "").split(",")[0]
    return "" if not NOBODY.search(t.author) else "its page names no author" + (", only %s, who uploaded it" % up if up else "")


def authors(ts):
    """Names once each, in order of the alphabet."""
    out = {}
    for t in ts:
        for a in re.split(r"; |, ", re.sub(r" \((ambientCG|Poly Haven)\)", "", t.author)):
            out.setdefault(a.casefold(), a)
    return [out[k] for k in sorted(out)]


def credits_txt(g, things):
    e, out = engine_says(), []
    S = lambda *names: [t for t in things if t.section in names]
    head = lambda t: out.extend(([""] if out else []) + ["# " + t])
    say = lambda t, first="", rest=None: out.extend(wrap(t, first, rest))
    lst = lambda label, items, first="", rest="    ", sep=", ": out.extend(pack(label, items, first, rest, sep))
    IN, IN2 = "    ", "        "
    notice = re.search(r"Copyright .*", read(ROOT / "tools/build/notices/rocketbox_MIT.txt")).group(0).strip()

    def one_by_one(ts, line):
        """The ones that ask for a credit, licence by licence, one line each."""
        for lic, xs in by_licence([t for t in ts if t.asks]):
            say(lic + (", share-alike" if "SA" in lic else ""))
            for t in xs:
                say(line(t), IN, IN2)

    def by_person(ts, item, site=lambda t: ""):
        """The same, all of one person's together."""
        for lic, xs in by_licence([t for t in ts if t.asks]):
            say(lic + (", share-alike" if "SA" in lic else ""))
            for key in sorted({(t.author, site(t)) for t in xs}, key=lambda k: k[0].casefold()):
                mine = sorted((t for t in xs if (t.author, site(t)) == key), key=lambda t: t.title)
                who = nobody(mine[0])[:1].upper() + nobody(mine[0])[1:] or key[0]
                lst("%s%s:" % (who, ", " + key[1] if key[1] else ""), [item(t) for t in mine], IN, IN2)

    head(g.name)
    say("The code, the shapes of the place and its baked light, the board, the T-shirt and jeans, the signs and the key poses were made for this game. Everything borrowed is named here, with thanks to everybody who shares their work. "
        "Where it says changed, we did the changing; nobody named here endorses the game. LICENSES.txt, which comes with the game, has this list again, with the link of every single thing, and the licences in full.")

    head("Music")
    say("All changed: coded again and played at one loudness. Nothing was cut or mixed.")
    one_by_one(S("Music"), lambda t: "“%s” %s, from %s (%s), %s" % (t.title, named(t), t.more["album"], t.more["year"], locator(t)))

    head("Sound")
    sfx = S("Sound effects", "Ambience")
    say("Real recordings, all changed: cut, high-passed, faded or looped, levelled. A number is a sound of freesound.org: freesound.org/s/ and the number.")
    by_person(sfx, lambda t: "“%s” (%s)" % (t.title, locator(t)))
    for lic, xs in by_licence([t for t in sfx if not t.asks]):
        for site, name in (("freesound.org", "freesound.org"), ("archive.org", "radio aporee, archive.org"), ("wikimedia.org", "Wikimedia Commons")):
            ys = [t for t in xs if site in t.link]
            if ys:
                lst("%s, %s:" % (lic, name), authors(ys))
    for t in things:
        if t.title.startswith("FSD50K"):
            say("Some came as lossless copies by way of “%s” %s, %s, %s" % (t.title, named(t), t.licence, locator(t)), "", IN)
    if S("Rooms"):
        say("What the place gives back: the recordings above run through impulse responses that were recorded in real places, changed (without their direct sound, some turned down).")
        one_by_one(S("Rooms"), lambda t: "“%s” %s, %s" % (t.title, named(t), locator(t)))

    head("Skater")
    for t in S("Skater"):
        if t.asks:
            say("%s: “%s” %s, %s. Changed: %s. %s" % (t.more["part"], t.title, named(t), "MIT, c%s" % notice[1:] if t.author == "Microsoft" else t.licence, t.changed, locator(t)), "", IN)
    lst("Body and skin, CC0 1.0:", authors([t for t in S("Skater") if not t.asks]))
    say("T-shirt, jeans, rig and moving cloth were made for this game; two poses of the CMU motion data (see Moves) shape the shirt.")

    head("Moves")
    say("Motion tracked from the film, then changed: cleaned, put on our skater, blended, some of it mirrored. What was tracked from a share-alike film is offered under the licence of that film.")
    cmu = next(t for t in things if t.licence == "CMU mocap terms")
    steps = [t for t in S("Motion") if t.more.get("measured")]
    films = [t for t in S("Motion") if t is not cmu and t not in steps]
    commons = lambda t: "Wikimedia Commons" if "wikimedia" in t.link else ""
    by_person(films, lambda t: "“%s”" % t.title + (lambda n: " (%s)" % "; ".join(n) if n else "")(([] if commons(t) else [locator(t)]) + ([clips(t)] if t.alike else [])), commons)
    for lic, xs in by_licence([t for t in films if not t.asks]):
        lst(lic + ":", ["“%s” %s" % (t.title, named(t)) for t in xs])
    say("One stride and how he stands after a fall: “%s”, %s; BVH conversion by %s (CMU mocap terms). Changed: %s." % ((cmu.title,) + tuple(cmu.author.split("; ")) + (cmu.changed.split("; ")[0],)), "", IN)
    say(CMU, IN, IN)
    if steps:
        say("Steps, measured: " + "; ".join("“%s” %s, %s" % (t.title, named(t), locator(t)) for t in steps) + " (%s). Changed: only numbers." % steps[0].licence, "", IN)

    head("Trees, plants and fittings")
    tr = S("Trees, plants and fittings")
    say("All changed: reduced, recoloured, repacked, drawn again for the distance.")
    one_by_one(tr, lambda t: "“%s”%s %s, %s" % (t.title, ", " + t.about.split(":")[0] + "," if "ORCA" in t.about else "", named(t), locator(t)))
    lst("CC0 1.0, polyhaven.com:", authors([t for t in tr if not t.asks]))
    for t in things:
        if t.title.startswith("Objaverse"):
            say("What is from sketchfab.com, the beanie and the shoes too, came by way of “%s” (%s; %s). Contains information from %s, which is made available under the ODC Attribution License (%s)." % (t.title, t.author, locator(t), t.title, t.licence), "", IN)

    head("Surfaces and skies")
    sf = S("Surfaces", "Skies")
    say("All changed: recoloured, flattened, repacked; the skies turned and warped to our sun.")
    for site in ("polyhaven.com", "ambientcg.com"):
        for lic, xs in by_licence([t for t in sf if site in t.link]):
            lst("%s, %s:" % (lic, site), authors(xs))
    one_by_one([t for t in sf if t.asks], lambda t: "“%s” %s, %s" % (t.title, named(t), locator(t)))

    head("Type")
    for t in S("Type"):
        say("“%s”, copyright %s %s, %s, %s. Not changed." % (t.title, t.more["years"], t.author, locator(t), t.licence), "", IN)

    if S("Marks"):
        head("Logo")
        say("The logo of Every belongs to Every, every.to. Not free: the mark of Every; it may not be taken from here. Not changed in its shape.")

    head("Engine")
    eng = S("Engine and libraries")
    say("This game uses %s, under the MIT licence: godotengine.org/license. Not changed." % eng[0].title)
    for l in e["licence"].splitlines():
        if l.startswith("Copyright"):
            say(re.sub(r" \(see AUTHORS\.md\)", "", l))
    for s in NOTICES:
        say(s)
    inside = [t for t in eng[1:] if "logo" not in t.title and not t.more.get("notice")]
    again = [t for t in eng[1:] if t.more.get("notice")]
    lst("Also in its program:", ["%s (%s; %s)" % (t.title, t.author.replace("; ", ", "), t.licence) for t in inside], "", IN, "; ")
    if again:
        one_by_one(again, lambda t: "“%s” %s, %s, %s. Changed: %s." % (t.title, named(t), t.licence, locator(t), t.changed))
    say("The notices of these, and of the %d parts by others that the engine lists, are in LICENSES.txt." % (len(e["components"]) - 1))
    for t in eng:
        if "logo" in t.title:
            say("The app's icon is still the “%s” %s, %s, not changed." % (t.title, named(t), t.licence))

    head("Licences")
    used = {t.licence for t in things}
    for l in LICENCES:
        if l in used and l != MARK:
            say("%s: %s" % (l, re.sub(r"^https://(www\.)?", "", LICENCES[l][0])))

    head("MIT licence")
    say("For the engine, and for the skater's head and other people (c%s):" % notice[1:])
    for para in re.split(r"\n\s*\n", e["texts"]["Expat"].strip()):
        say(para)
    return "\n".join(out) + "\n"


# ------------------------------------------------------------------------------------------------ LICENSES.txt

def licenses_txt(g, things):
    e, out = engine_says(), []
    rule = "=" * 96

    def part(t):
        out.extend((["", ""] if out else []) + [rule, t.upper(), rule, ""])

    def para(t, first="", rest=None):
        out.extend(textwrap.wrap(re.sub(r"\s+", " ", t), 96, initial_indent=first, subsequent_indent=first if rest is None else rest, break_long_words=False, break_on_hyphens=False))

    out += [g.name.upper() + ": CREDITS, NOTICES AND LICENCES", ""]
    para("Written by tools/build/sources.py. Part 1 names everything borrowed whose licence asks for a credit, with its link and what was changed. Part 2 thanks those who ask for nothing. "
         "Part 3 is the engine's own licence, part 4 the notices of everything inside the engine, part 5 the texts of their licences, part 6 the other licences that have to come along.")
    part("1. Borrowed work that asks for a credit")
    para("The links to the licences:")
    for l in LICENCES:
        if l != MARK and any(t.licence == l for t in things):
            out.append("  %s: %s" % (l, LICENCES[l][0]))
    out.append("")
    if any(t.licence == MARK for t in things):
        para("The logo of Every belongs to Every. It is no free work and may not be taken from here.")
    para("What was tracked from share-alike films (the clips named below in anim/clips.json) is offered under the licence of its film.")
    for s in SECTIONS:
        ts = [t for t in things if t.section == s and t.asks]
        if ts:
            out += ["", s.upper(), ""]
            for t in ts:
                para("“%s”%s" % (t.title, " (%s)" % t.about if t.about else ""))
                para("%s. %s%s, %s" % ((named(t)[0].upper() + named(t)[1:]).rstrip("."), t.licence, " (share-alike)" if t.alike else " (%s)" % t.note if t.note else "", terms(t.licence)[0]), "  ")
                out.append("  From %s" % t.link + (", taken %s" % t.taken if t.taken else ""))
                para("Changed: %s" % t.changed if not t.changed.startswith("not changed") else t.changed[0].upper() + t.changed[1:], "  ")
                if s != "Collections some of it was taken through":
                    para("In: " + ", ".join(p.replace("app:", g.name + ".app/") + (" (%s)" % ", ".join(v) if v else "") for p, v in t.ships.items()), "  ", "      ")
                out.append("")
    obj = next((t for t in things if t.title.startswith("Objaverse")), None)
    if obj:
        para("Contains information from Objaverse 1.0, which is made available under the ODC Attribution License (%s)." % LICENCES["ODC-By 1.0"][0])
    part("2. Borrowed work that asks for nothing")
    for lic, xs in by_licence([t for t in things if not t.asks]):
        para("%s, %s" % (lic, terms(lic)[0]))
        for s in SECTIONS:
            ys = [t for t in xs if t.section == s]
            out += ["", "  " + s.upper(), ""] if ys else []
            for t in ys:
                para("“%s” %s" % (t.title, named(t)), "  ", "      ")
                out.append("      " + t.link)
        out.append("")
    part("3. Godot Engine")
    out += e["licence"].strip().splitlines()
    out.append("")
    for s in NOTICES:
        para(s)
    part("4. Notices of what is inside the engine")
    para("As the engine lists them; the texts of the licences are in part 5. After each name: the files it is in, whose it is, its terms.")
    out.append("")
    for c in e["components"][1:]:
        out.append(c["name"])
        for p in c["parts"]:
            para("Files: " + ", ".join(p["files"]), "  ", "      ") if p.get("files") else None
            out.extend("  Copyright (c) " + x for x in p["copyright"])
            out.append("  Terms: " + p["license"])
        out.append("")
    para("Also in the engine's program, though not in its list (the crates accesskit, accesskit_consumer and accesskit_macos are AccessKit, above):")
    out.append("")
    for n, who, lic, link, notice, what in INSIDE:
        out += [n, "  " + link] + ["  " + x for x in notice.split("\n")] + ["  Terms: %s" % {"MIT": "Expat (the MIT licence)", "Apache 2.0": "Apache-2.0, the Apache License, Version 2.0", "BSD 3-Clause": "BSD-3-clause"}[lic], ""]
    part("5. Texts of the licences in part 4")
    for k, v in e["texts"].items():
        out += ["-" * 96, k, "-" * 96, ""] + v.strip("\n").splitlines() + [""]
    part("6. Other licences and notices")
    out += ["DINish (the game's type)", ""] + read(g.dir / "fonts/DINish-OFL.txt").strip().splitlines()
    out += ["", "-" * 96, "Microsoft Rocketbox avatar library (the skater's head; other people and what they do)", "-" * 96, ""] + read(ROOT / "tools/build/notices/rocketbox_MIT.txt").strip().splitlines()
    for t in things:
        if t.more.get("notice"):
            out += ["", "-" * 96, "%s (%s)" % (t.title, ", ".join(sorted(t.files))), "-" * 96, ""] + read(ROOT / "tools/build/notices" / t.more["notice"]).strip().splitlines()
    out += ["", "-" * 96, "CMU Graphics Lab Motion Capture Database (one stride, how he stands, and poses of the shirt)", "-" * 96, ""]
    para(CMU)
    out.append("")
    out += read(ROOT / "tools/build/notices/cmu_usage.txt").strip().splitlines()
    return "\n".join(x.rstrip() for x in out) + "\n"


# ------------------------------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--game", default=str(ROOT / "game"))
    ap.add_argument("--check", action="store_true")
    a = ap.parse_args()
    g = Game(Path(a.game).resolve())
    things = everything(g)
    wrong = 0
    for p, text in ((ROOT / "SOURCES.md", sources_md(g, things)), (g.dir / "CREDITS.txt", credits_txt(g, things)), (g.dir / "LICENSES.txt", licenses_txt(g, things))):
        same = read(p) == text
        wrong += not same
        if not a.check and not same:
            p.write_text(text, encoding="utf-8")
        print("%s %s, %d lines%s" % ("as it was:" if same else "is out of date:" if a.check else "written:", p, text.count("\n"), ""))
    n = Counter(t.licence for t in things if not t.section.startswith("Collections"))
    print("%d files ship; %d things borrowed (%s)" % (len(g.ships), sum(n.values()), ", ".join("%s: %d" % x for x in n.most_common())))
    for f in unlisted(g, things):
        print("NOT ACCOUNTED FOR: %s" % f)
    sys.exit(1 if a.check and wrong else 0)


if __name__ == "__main__":
    main()
