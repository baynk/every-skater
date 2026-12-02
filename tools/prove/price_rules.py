#!/usr/bin/env python3
"""price_rules.py OUT_DIR [NAME...]: copies of game/src/score/line_score.gd with one rule changed (or several), for game/tests/prove/price_try.gd."""
import os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = open(os.path.join(ROOT, "game/src/score/line_score.gd")).read()


def sub(a, b):
    def f(s):
        assert s.count(a) == 1, (s.count(a), a)
        return s.replace(a, b)
    return f


def const(name, value):
    def f(s):
        t, n = re.subn(r"(?m)^const %s := [^#\n]*" % name, "const %s := %s  " % (name, value), s)
        assert n == 1, name
        return t
    return f


ADD_COUNTS = "	counts = counts and not late\n"
TOUCH = """func _touch(spot: int) -> void:
	if spot == 0 or spots.has(spot):
		return
"""
# one trick opens so many places of a line
SAME = lambda most: [
    sub("var _late := false ", "var _opened := {}\nvar _main := \"\"\nvar _late := false "),
    sub("	spots = {}\n	mult = 1\n	patience = PATIENCE\n", "	spots = {}\n	_opened = {}\n	mult = 1\n	patience = PATIENCE\n"),
    sub("	if counts:\n		_touch(spot)\n", "	if counts:\n		_main = String(parts[0][0]) if not parts.is_empty() else key\n		_touch(spot)\n		_main = \"\"\n"),
    sub(TOUCH, TOUCH + "	if _main != \"\":\n		if int(_opened.get(_main, 0)) >= %d:\n			return\n		_opened[_main] = int(_opened.get(_main, 0)) + 1\n" % most),
    sub("					_touch(grind.group)\n					for s: int in grind.on:\n						_touch(s)\n", "					_main = \"grind \" + String(grind.type)\n					_touch(grind.group)\n					_main = \"\"\n					for s: int in grind.on:\n						_touch(s)\n"),
]
R = {
    "no_meant": [sub("				air.late = false\n", "				pass\n")],
    "crouch_05": [const("CROUCH", "0.5")],
    "crouch_0": [const("CROUCH", "0.0")],
    "fresh_spot_02": [const("FRESH_SPOT", "0.20")],
    "no_fresh_line": [const("FRESH_LINE", "99")],
    "same_2": SAME(2),
    "same_1": SAME(1),
    "place_paid_40": [sub("		pr.why = _cost_why\n		_cost = 0.0\n", "		pr.why = _cost_why\n		_cost = 0.0\n	counts = counts and got >= 40.0\n")],
    "place_paid_50": [sub("		pr.why = _cost_why\n		_cost = 0.0\n", "		pr.why = _cost_why\n		_cost = 0.0\n	counts = counts and got >= 50.0\n")],
    "place_paid_80": [sub("		pr.why = _cost_why\n		_cost = 0.0\n", "		pr.why = _cost_why\n		_cost = 0.0\n	counts = counts and got >= 80.0\n")],
    "place_paid_60": [sub("		pr.why = _cost_why\n		_cost = 0.0\n", "		pr.why = _cost_why\n		_cost = 0.0\n	counts = counts and got >= 60.0\n")],
    "flat_keeps_less": [sub("(clampf(pay * 2.0, 0.0, 1.0) if pay > 0.1 and pts >= TAP else 0.0)", "(clampf(pay * (2.0 if spot != 0 else 1.0), 0.0, 1.0) if pay > 0.1 and pts >= TAP else 0.0)")],
    "flat_keeps_none": [sub("(clampf(pay * 2.0, 0.0, 1.0) if pay > 0.1 and pts >= TAP else 0.0)", "(clampf(pay * 2.0, 0.0, 1.0) if pay > 0.1 and pts >= TAP and spot != 0 else 0.0)")],
    "tap_40": [const("TAP", "40.0")],
    "trick_wears_more": [const("STALE_TRICK", "[1.0, 0.55, 0.32, 0.2, 0.12, 0.06]")],
    "part_wears_more": [const("STALE_PART", "[1.0, 0.75, 0.55, 0.4, 0.28, 0.2, 0.14, 0.1, 0.07, 0.05]")],
    "spot_wears_more": [const("STALE_SPOT", "[1.0, 0.5, 0.3, 0.2, 0.15]")],
}
FACE = "	if landed and dest != 0 and dest == a.group and ((e.get(\"up\", Vector3.UP) as Vector3).y < SHAPE or absf(drop) >= OFF_OF):\n"
UPON = "		if drop <= -UP_ON or steep < SHAPE:\n			return dest\n"
OFFS = "	if a.group != 0 and (a.slope < SHAPE or a.kind == \"roll\"):\n"
R["face_up"] = [sub(FACE, "	if landed and dest != 0 and dest == a.group and ((e.get(\"up\", Vector3.UP) as Vector3).y < SHAPE and (a.climb >= 0.8 or a.kind != \"pop\") or absf(drop) >= OFF_OF):\n")]
R["slopes_up"] = R["face_up"] + [
    sub(UPON, "		if drop <= -UP_ON or steep < SHAPE and (drop <= -0.2 or drop >= 0.3 or a.kind != \"pop\"):\n			return dest\n"),
    sub(OFFS, "	if a.group != 0 and (a.slope < SHAPE and (a.climb >= 0.8 or drop >= 0.5 or a.kind != \"pop\" or not landed) or a.kind == \"roll\"):\n"),
]
R["late_meant"] = R["no_meant"]
# what sort of trick: its parts say so
SORT = """

static func _sort_of(parts: Array, name: String) -> String:
	var has := {}
	for p in parts:
		has[String(p[0]).get_slice(" ", 0)] = true
	if has.has("grind"):
		return "stall" if name.contains("Stall") or name.contains("Fakie") else "grind"
	if has.has("grab"):
		return "grab"
	if has.has("flip"):
		return "flip and spin" if has.has("spin") else "flip"
	for k in ["spin", "manual", "wallride", "revert"]:
		if has.has(k):
			return k
	return "else"
"""
ROW = lambda f: [
    sub("var _late := false ", "var _row := \"\"\nvar _row_n := 0\nvar _late := false "),
    sub("	var worn := minf(st, flat) * sp\n", "	var worn := minf(st, flat) * sp\n	var so := _sort_of(parts, key)\n	var rn: int = _row_n if so == _row else 0\n	worn *= float(%s[mini(rn, %d)])\n" % (f, f.count(","))),
    sub("	used_trick[key] = int(used_trick.get(key, 0)) + 1\n", "	used_trick[key] = int(used_trick.get(key, 0)) + 1\n	var sort_ := _sort_of(parts, key)\n	_row_n = _row_n + 1 if sort_ == _row else 1\n	_row = sort_\n"),
    lambda s: s + SORT,
]
R["row_a"] = ROW("[1.0, 1.0, 0.8, 0.6, 0.45, 0.35]")
R["row_b"] = ROW("[1.0, 0.85, 0.65, 0.5, 0.4, 0.3]")
R["row_c"] = ROW("[1.0, 1.0, 0.7, 0.45, 0.3, 0.2]")
SORT2 = SORT.replace('return "stall" if name.contains("Stall") or name.contains("Fakie") else "grind"', 'return ("flip " if has.has("flip") else "") + ("stall" if name.contains("Stall") or name.contains("Fakie") else ("slide" if name.contains("slide") else "grind"))')
ROW2 = lambda f: ROW(f)[:-1] + [lambda s: s + SORT2, sub("	_crouch = CROUCH\n	_trail.clear()\n", "	_crouch = CROUCH\n	_row = \"\"\n	_row_n = 0\n	_trail.clear()\n")]
R["row_d"] = ROW2("[1.0, 1.0, 0.7, 0.45, 0.3, 0.2]")
R["row_e"] = ROW2("[1.0, 1.0, 0.75, 0.5, 0.35, 0.25]")
R["row_f"] = ROW2("[1.0, 0.9, 0.65, 0.45, 0.3, 0.2]")
R["row_g"] = ROW2("[1.0, 1.0, 0.6, 0.35, 0.2, 0.1]")
# (the game's own rule, with parts of it changed)
OPEN = "	_row_n = mini(_row_n, 1)\n	_trail.clear()\n"
R["no_row"] = [const("ROW", "[1.0]")]
R["keep"] = [sub(OPEN, "	_trail.clear()\n")]
R["hard"] = [const("ROW", "[1.0, 1.0, 0.6, 0.35, 0.2, 0.15]")]
R["harder"] = [const("ROW", "[1.0, 0.85, 0.5, 0.3, 0.15, 0.1]")]
R["meant"] = [sub("				air.late = false\n", "				pass\n")]
R["manual_old"] = [sub("20.0 + (10.0 if not m.nose else 13.0) * minf(m.d, 12.0)", "18.0 + (9.0 if not m.nose else 12.0) * minf(m.d, 10.0)")]
R["manual_no_place"] = [sub("_add(d.name, d.key, d.pts, d.spot, 1.0, d.parts, m.tight, d.pts >= PLACE_MIN)", "_add(d.name, d.key, d.pts, d.spot, 1.0, d.parts, m.tight, d.pts >= PLACE_MIN * 2.0)")]
R["same2"] = SAME(2)
R["same2_manual"] = SAME(2) + R["manual_no_place"]
R["same2_hard"] = SAME(2) + R["hard"]
VAR = lambda expr: [
    sub("var _late := false ", "var _sorts := {}\nvar _late := false "),
    sub("	_crouch = CROUCH\n	_trail.clear()\n", "	_crouch = CROUCH\n	_sorts = {}\n	_trail.clear()\n"),
    sub("	mult = maxi(1, spots.size())\n	feed.append", "	mult = maxi(1, spots.size() + %s)\n	feed.append" % expr),
    sub("	base += got\n", "	if got >= 40.0:\n		_sorts[_sort_of(parts, key)] = true\n		if not spots.is_empty():\n			mult = maxi(1, spots.size() + %s)\n	base += got\n" % expr),
    lambda s: s + SORT if "func _sort_of" not in s else s,
]
R["var_2"] = VAR("maxi(0, _sorts.size() - 2)")
R["var_1"] = VAR("maxi(0, _sorts.size() - 1)")
COMBOS = {
    "W1": ["row_a", "same_2"],
    "W2": ["row_a", "same_2", "no_meant"],
    "W3": ["var_2", "same_2"],
    "W4": ["var_2", "row_a", "same_2"],
    "W5": ["var_2", "row_a", "same_2", "no_meant"],
    "V1": ["face_up"],
    "V2": ["slopes_up"],
    "V3": ["slopes_up", "same_2"],
    "V4": ["slopes_up", "same_2", "place_paid_50"],
    "V5": ["slopes_up", "same_2", "place_paid_50", "no_meant"],
    "V6": ["slopes_up", "same_2", "place_paid_60", "no_meant"],
    "V7": ["slopes_up", "same_2", "no_meant"],
    "A": ["no_meant", "same_2"],
    "B": ["no_meant", "same_2", "flat_keeps_less"],
    "C": ["no_meant", "same_2", "place_paid_40"],
    "D": ["no_meant", "same_2", "flat_keeps_less", "crouch_05"],
    "E": ["no_meant", "same_1"],
    "F": ["same_2", "spot_wears_more"],
    "N": ["same_2", "place_paid_60"],
    "O": ["same_1", "place_paid_60"],
    "P": ["same_2", "place_paid_60", "tap_40"],
    "Q": ["same_2", "place_paid_60", "spot_wears_more"],
    "S": ["same_2", "place_paid_80"],
    "T": ["place_paid_80"],
    "U": ["same_2", "place_paid_80", "no_fresh_line"],
    "G": ["no_meant", "same_2", "place_paid_60"],
    "H": ["no_meant", "same_2", "place_paid_50"],
    "I": ["no_meant", "same_2", "place_paid_50", "tap_40"],
    "J": ["no_meant", "same_2", "place_paid_60", "spot_wears_more"],
    "K": ["no_meant", "same_2", "place_paid_60", "trick_wears_more"],
    "L": ["no_meant", "same_1", "place_paid_60"],
    "M": ["no_meant", "same_2", "place_paid_60", "tap_40", "crouch_05"],
}

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for name in sys.argv[2:] or list(R) + list(COMBOS):
        s = SRC.replace("class_name LineScore\n", "", 1)
        for r in COMBOS.get(name, [name]):
            for f in R[r]:
                s = f(s)
        open(os.path.join(out, name + ".gd"), "w").write(s)
    print(len(os.listdir(out)), "rules in", out)
