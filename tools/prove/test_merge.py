#!/usr/bin/env python3
"""merge.py on made-up results: what it says has to be what is in them, and results of different checks are never
added up. Run: .venv/bin/python tools/prove/test_merge.py"""
import base64, gzip, json, os, re, struct, sys, tempfile, time, unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import merge

L, S = "aa11", "bb22"


def put(d, name, rows):
    with open(os.path.join(d, name), "w") as f:
        for r in rows:
            f.write(json.dumps(r) + "\n")


def chunk(i, faults=None, failed=None, runs=100):
    return {"chunk": i, "chunks": 2, "all_patches": 20, "all_borders": 3, "patches": 10, "reached": 9, "ticks": 7200, "borders": 1, "borders_buried": 0,
            "borders_untried": 0, "outside_runs": 2, "secs": 1.0, "same_fps": [5, 0], "runs": {"air still any": runs}, "skips": {"too close": 4}, "falls": {"Fell": 2},
            "outside_faults": {}, "failed": failed or {}, "faults": faults or {},
            "missed": [{"i": i, "object": "plaza/Bench", "p": [0, 0, 0], "n": [0, 1, 0], "area": 0.5, "tried": 3, "reasons": {"buried": 1}}],
            **({"columns": {"n": 900, "empty": 1, "at": [[1, 2]]}} if i == 0 else {})}


def fault(check, obj, n, pos):
    ex = {"fault": {"check": check, "tick": 12}, "run": {"kind": "air", "pos": pos, "vel": [0, 0, 3], "up": [0, 1, 0], "fwd": [0, 0, 1], "seed": 7, "tape": [[0, 0, 0, 0]], "mode": "still", "fps": 120}}
    return {"check": check, "object": obj, "state": "AIR>AIR", "n": n, "kinds": {"air": n}, "examples": [ex] * min(n, 3)}


class Merge(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = os.path.join(self.t.name, "work")
        self.o = os.path.join(self.t.name, "out")
        os.makedirs(self.d)
        os.makedirs(self.o)

    def tearDown(self):
        self.t.cleanup()

    # ---- A

    def test_only_the_newest_version_of_the_checks_is_read(self):
        put(self.d, "surf_%s_%s_v1111_0of1.jsonl" % (L, S), [chunk(0, {"k": fault("below", "a/Old", 5, [1, 1, 1])}, {"below": {"air still any": 5}})])
        time.sleep(0.02)
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [chunk(0), chunk(1)])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertEqual(res["programs"], "2222")
        self.assertEqual(res["runs"], 200)
        self.assertEqual(res["failed_runs"], {})
        self.assertTrue(res["complete"])

    def test_a_picture_that_goes_through_things_is_given_in_full_and_nothing_judged_is_left_out_of_the_zeros(self):
        a = chunk(0, {"k": fault("through drawn body", "plaza/Wall", 1, [1, 2, 3])}, {"through drawn body": {"air still any": 1}})
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [a, chunk(1)])
        res, text = merge.surfaces(self.d, L, S, self.o)
        full = [json.loads(x) for x in open(os.path.join(self.o, "reproductions.jsonl"))]
        self.assertEqual([e["check"] for e in full], ["through drawn body"])
        told = "\n".join(text)
        for c in merge.ORDER:
            if c not in merge.NOTES:
                self.assertIn("\n" + c + " ", told)      # with its count, be it 0

    def test_faults_are_counted_by_check_and_object_and_the_bad_ones_are_given_in_full(self):
        a = chunk(0, {"k": fault("through body", "plaza/Wall", 3, [1, 2, 3]), "q": fault("snap", "plaza/Wall", 9, [4, 4, 4])}, {"through body": {"air still any": 3}, "snap": {"air still any": 9}})
        b = chunk(1, {"k": fault("through body", "plaza/Wall", 2, [5, 5, 5]), "z": fault("below", "hall/Floor", 1, [6, 6, 6])}, {"through body": {"air still any": 2}, "below": {"air still any": 1}})
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertEqual(res["failed_runs"], {"through body": 5, "snap": 9, "below": 1})
        rep = [json.loads(x) for x in open(os.path.join(self.o, "reproductions.jsonl"))]
        self.assertEqual(sorted({(r["check"], r["object"]) for r in rep}), [("below", "hall/Floor"), ("through body", "plaza/Wall")])
        self.assertEqual(len(rep), 6)           # every example of the bad checks, none of the notes
        tsv = open(os.path.join(self.o, "faults_by_object.tsv")).read()
        self.assertIn("through body\tplaza/Wall\t5", tsv)
        self.assertIn("snap (note)\tplaza/Wall\t9", tsv)
        self.assertIn("with nothing below: 1", "\n".join(text))
        first = [x for x in text if x.startswith("through body") or x.startswith("below") or x.startswith("snap")]
        self.assertTrue(first[0].startswith("through body"))

    def test_wheels_in_the_ground_are_given_in_full_and_the_low_ends_of_sides_are_counted(self):
        a = chunk(0, {"k": fault("sunk", "plaza/Quarter", 2, [1, 2, 3])}, {"sunk": {"side neutral any": 2}})
        a.update({"sides": 30, "sides_ridden": 28})
        b = chunk(1)
        b.update({"sides": 12, "sides_ridden": 12})
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertEqual(res["failed_runs"], {"sunk": 2})
        self.assertEqual([json.loads(x)["check"] for x in open(os.path.join(self.o, "reproductions.jsonl"))], ["sunk"] * 2)
        self.assertIn("low ends of the sides of banks and transitions ridden over: 40 (2 more have no room)", "\n".join(text))

    def test_the_surfaces_are_told_by_obstacle_and_angle(self):
        a = chunk(0, {"k": fault("through body", "plaza/Wall", 2, [1, 2, 3])}, {"through body": {"air neutral any": 2}})
        a["by"] = {"3 Long Wall": {"air 0": [10, {"through body": 2, "snap": 5}], "air -45": 10}, "lot/post": {"air 0": [4, {"snap": 1}]}}
        b = chunk(1)
        b["by"] = {"3 Long Wall": {"air 0": [5, {"through body": 1}], "roll at 70": [3, {"stopped": 1}]}}
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertEqual(res["by_angle"]["air 0"], {"runs": 19, "through body": 3, "snap": 6})
        self.assertEqual(res["by_angle"]["roll at 70"], {"runs": 3, "stopped": 1})
        rows = open(os.path.join(self.o, "by_obstacle_and_angle.tsv")).read().split("\n")
        self.assertIn("3 Long Wall\tair 0\t15\tthrough body 3, snap (note) 5", rows)
        self.assertIn("3 Long Wall\tair -45\t10\t", rows)
        told = "\n".join(text)
        self.assertIn("driven at: 2 obstacles and other things; nothing judged wrong at 1 of them", told)
        line = [x for x in text if x.strip().startswith("3 Long Wall")]
        self.assertEqual(len(line), 1)
        self.assertIn("through body 3 of 28 (air 0: 3 of 15)", line[0])
        self.assertIn("stopped 1 of 28 (roll at 70: 1 of 3)", line[0])
        self.assertNotIn("snap", line[0])
        self.assertFalse([x for x in text if x.strip().startswith("lot/post")])      # (only notes)

    def test_drop_ins_are_told_by_how_fast_he_rolled_to_the_lip(self):
        """What is told, not judged (main, Nov 28): how many, under 4 m/s, 4 to 5, 5 to 6.6."""
        a, b = chunk(0), chunk(1)
        a["drop_ins"], b["drop_ins"] = [3, 2, 1, 0], [1, 0, 4, 0]
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertEqual(res["drop_ins"], {"under 4 m/s": 4, "4 to 5": 2, "5 to 6.6": 5, "over 6.6": 0})
        self.assertIn("rolled over a coping and down the wall (drop_in; told, not judged): 11, by the speed he rolled to it: under 4 m/s 4, 4 to 5 2, 5 to 6.6 5, over 6.6 0", "\n".join(text))

    def test_the_furthest_drawn_apart_from_where_they_are_are_told_place_by_place(self):
        def ex(by, pos, deg, v):
            return {"fault": {"check": "drawn apart", "tick": 12, "by": by, "pos": pos, "before": v, "wall": "(0, 0, 1)", "deg": deg}, "run": {"kind": "air", "pos": "(1, 2, 3)", "vel": "(0, 0, 3)", "up": "(0, 1, 0)", "fwd": "(0, 0, 1)", "seed": 7, "tape": [[0, 0, 0, 8]], "mode": "mash", "fps": 120}}
        f = {"check": "drawn apart", "object": "plaza/Wall", "state": "AIR>WALL", "n": 9, "kinds": {"air mash 120": 9},
             "examples": [ex(0.31, "(5.0, 1.0, 2.0)", 64.0, "(0, 0, -5)"), ex(0.30, "(5.1, 1.1, 2.0)", 20.0, "(4, 0, -2)"), ex(0.28, "(9.0, 1.0, 2.0)", 88.0, "(0, -1, -6)")]}
        g = dict(f, object="hall/Pier", n=4, examples=[ex(0.335, "(-7.0, 1.0, 2.0)", 45.5, "(3, 0, -3)")])
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [chunk(0, {"k": f}, {"drawn apart": {"air mash 120": 9}}), chunk(1, {"k": g}, {"drawn apart": {"air mash 120": 4}})])
        res, text = merge.surfaces(self.d, L, S, self.o)
        # (two within half a metre of one another are one place: the further is told)
        self.assertEqual([(q["by"], q["object"], q["deg"]) for q in res["drawn_apart"]], [(0.335, "hall/Pier", 45.5), (0.31, "plaza/Wall", 64.0), (0.28, "plaza/Wall", 88.0)])
        told = "\n".join(text)
        self.assertIn("furthest drawn apart from where he is", told)
        self.assertIn("0.335 m  hall/Pier  AIR>WALL at (-7.0, 1.0, 2.0), 46 degrees to the wall (90: straight at it), 4.2 m/s", told)
        # (a ride or a plant, and how far apart he was drawn before, if it says so)
        g["examples"][0]["fault"].update(plant=True, was=0.12)
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [chunk(0, {"k": f}, {"drawn apart": {"air mash 120": 9}}), chunk(1, {"k": g}, {"drawn apart": {"air mash 120": 4}})])
        res, text = merge.surfaces(self.d, L, S, self.o)
        self.assertIn("0.335 m  hall/Pier  AIR>WALL (plant, 0.12 m apart before) at (-7.0, 1.0, 2.0)", "\n".join(text))

    # ---- B

    def edge(self, i, side):
        h = [0] * 20
        none = {"n": 0, "locked": 0, "skips": {}, "fails": {}}
        return {"id": i, "all_edges": 2, "zone": "plaza", "name": "Rail", "kind": "rail", "length": 5.0, "points": 100, "floating": 0, "float_at": [], "mid": [0, 0, 0], "in_play": 1, "errors": 0, "verdict": "good", "rate": 1.0,
                "tries": {"all": [10, 9, 1], "5 degrees": [10, 9, 1]}, "skips": {"way": 2}, "ends": {"end": 9}, "fails": {}, "faults": {}, "neg": {"by": {}, "pulled": 0, "missed_help": 0}, "scan": {}, "ground": none, "lip": none,
                "full": {"n": 2, "good": 2, "why": {}}, "lock_stats": {"dist_hist": h, "dy_hist": h, "deg_hist": h, "pull_hist": h, "dist_max": 0.1, "deg_max": 4.0, "pull_max": 0.2}, **({"side": side} if side else {})}

    def test_jumps_to_the_side_are_told_by_how_far(self):
        a = {"n": 12, "by": {"pop 0.30": [4, 4, 0], "pop 0.75": [4, 1, 0], "late 0.30": [4, 2, 1]}, "pulled": 1, "must": 5, "missed_help": 2, "skips": {"too near the end": 3}}
        b = {"n": 4, "by": {"pop 0.30": [4, 2, 1]}, "pulled": 0, "must": 4, "missed_help": 0, "skips": {"too near the end": 1, "the edge slopes": 2}}
        put(self.d, "edges_%s_%s_v3333_0of1.jsonl" % (L, S), [self.edge(0, a), self.edge(1, b)])
        res, text = merge.edges(self.d, L, S, self.o)
        q = res["from_beside_it"]
        self.assertEqual(q["n"], 16)
        self.assertEqual(q["by"]["pop 0.30"], {"flights": 8, "locked": 6, "on_another": 1})
        self.assertEqual((q["pulled"], q["must"], q["missed_help"]), (1, 9, 2))
        self.assertEqual(q["skips"], {"too near the end": 4, "the edge slopes": 2})
        told = "\n".join(text)
        self.assertIn("beside it on the ground", told)
        self.assertIn("2 of 9", told)
        # and results without that part are read as before
        put(self.d, "edges_%s_%s_v3333_0of1.jsonl" % (L, S), [self.edge(0, None), self.edge(1, None)])
        res, text = merge.edges(self.d, L, S, self.o)
        self.assertEqual(res["from_beside_it"]["n"], 0)

    def test_locks_from_over_ten_centimetres_are_a_line_of_their_own(self):
        """Bars are taken from up to 0.12 m with a truck on them first (main, Nov 27): how often is told."""
        a, b = self.edge(0, None), self.edge(1, None)
        a["lock_stats"].update(n=40, bars=30, bar_high=2, bar_high_max=0.1134)
        b["lock_stats"].update(n=10, bars=10, bar_high=1, bar_high_max=0.104)
        put(self.d, "edges_%s_%s_v3333_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.edges(self.d, L, S, self.o)
        self.assertEqual(res["bars_from_over_10_cm"], {"locks": 50, "on_bars": 40, "from_10_to_12_cm": 3, "most": 0.113})
        self.assertIn("taken from between 0.10 and 0.12 m over a bar (a truck on it first; told, not judged): 3 of 40 locks on bars, at most 0.113 m", "\n".join(text))

    def test_flights_without_a_finger_on_LOCK_are_told(self):
        a, b = self.edge(0, None), self.edge(1, None)
        a["unasked"], b["unasked"] = {"n": 9, "locked": 2}, {"n": 4, "locked": 0}
        put(self.d, "edges_%s_%s_v3333_0of1.jsonl" % (L, S), [a, b])
        res, text = merge.edges(self.d, L, S, self.o)
        self.assertEqual(res["without_lock"], {"n": 13, "locked": 2})
        self.assertIn("no finger on LOCK: 13 flights, locked 2", "\n".join(text))
        put(self.d, "edges_%s_%s_v3333_0of1.jsonl" % (L, S), [self.edge(0, None)])
        self.assertNotIn("no finger", "\n".join(merge.edges(self.d, L, S, self.o)[1]))

    # ---- C

    def lines(self, d=None, more=None):
        d = d or self.d
        spots = {"1": ["Ledge", "ledge", "plaza"], "2": ["Rail", "rail", "plaza"], "3": ["Bank", "bank", "hall"], "4": ["Pole", "rail", "hall"], "5": ["Kerb", "kerb", "hall"], "10000": ["gap Big", "gap", ""], "10001": ["gap Small", "gap", ""]}
        ways = {"1": {"grind": 4}, "2": {"grind": 2}, "3": {"up": 3}, "4": {}, "5": {"grind": 1}, "10000": {"gap": 2}, "10001": {}}
        json.dump({"spots": {k: {"name": v[0], "kind": v[1], "zone": v[2], "ways": ways[k]} for k, v in spots.items()}, "gaps": ["Big", "Small"], "spawns": ["A"], "level": L}, open(os.path.join(d, "places_%s_%s_v77aa.json" % (L, S)), "w"))
        row = {"round": 0, "secs": 10, "tries": 100, "lines": 2, "nodes": 50, "live": 20, "by_how": {"grind": [80, 40]}, "tries_of": {"1": [50, 30, 0, 0], "2": [20, 8, 3, 1], "5": [9, 0, 1, 0]},
               "why_of": {"5": {"grind: never came down": 7, "grind: fell": 2}}, "links": {"1>2": [10, 20.0, 1.0, 4.0], "2>3": [2, 9.0, 4.0, 5.0]}, "kinds": {"grind": 60}, "names": {"Boardslide": 60},
               "spots_landed": {"1": 30, "2": 9, "3": 4, "10000": 1}, "in_line": {"1": 2, "2": 2, "3": 2}, "tick_s": 360.0}
        row.update(more or {})
        put(d, "finds_%s_%s_v77aa_0of2.jsonl" % (L, S), [row])
        put(d, "finds_%s_%s_v77aa_1of2.jsonl" % (L, S), [row])

        def line(seq, ticks, value, secs, spawn):
            return {"seq": seq, "value": value, "mult": len(seq), "node": 0, "ticks": ticks, "times": 2, "start": {"pos": [0, 0, 0], "dir": [0, 0, 1]}, "spawn": spawn, "line_tick": 10, "secs": secs, "tricks": [{"name": "Boardslide", "spot": seq[0], "kind": "grind", "pts": 50, "t0": 1, "t1": 2, "tick": 100}]}

        def write(name, ls):
            with gzip.open(os.path.join(d, name), "wt") as f:
                json.dump({"nodes": {"0": [-1, "AAAA"]}, "lines": ls}, f)
        write("lines_%s_%s_v77aa_0of2_r0.json.gz" % (L, S), [line([1, 2, 3], 900, 500, 7.0, 0), line([2, 1, 3], 950, 400, 7.5, -1)])
        write("lines_%s_%s_v77aa_1of2_r0.json.gz" % (L, S), [line([1, 2, 3], 800, 450, 6.0, 0), line([1, 2, 3, 10000], 1500, 2000, 12.0, 0)])

    def test_lines_are_different_by_their_obstacles_and_dead_spots_are_told_with_the_reason(self):
        self.lines()
        res, text = merge.lines(self.d, L, S, self.o, 8)
        self.assertEqual(res["different_lines"], 3)
        self.assertEqual(res["by_obstacles"], {"3": 2, "4": 1})
        self.assertEqual(res["tries"], 200)
        self.assertEqual(res["longest"]["obstacles"], 4)
        self.assertEqual(res["asked_for"], 10)                  # eight lines that have a name, two gaps
        self.assertFalse(res["more_than_planned"])
        self.assertEqual(res["from_a_spawn"], 2)
        dead = {q["name"]: q["why"] for q in res["never_landed"]}
        self.assertEqual(sorted(dead), ["Kerb", "Pole", "gap Small"])
        self.assertIn("never came down", dead["Kerb"])
        self.assertIn("no way", dead["Pole"])
        self.assertEqual([q["name"] for q in res["landed_but_in_no_line"]], [])
        self.assertEqual(res["gaps_landed"], 1)
        # 1>2: 2.0 s on the average, 2>3: 4.5 s
        self.assertEqual(res["links"], 2)
        self.assertAlmostEqual(res["link_secs"]["share_under_3"], 20 / 24.0, places=3)
        self.assertIn("Rail", [q["name"] for q in res["slow_to_leave"]])
        idx = gzip.open(os.path.join(self.o, "lines.tsv.gz"), "rt").read().splitlines()
        self.assertEqual(len(idx), 4)

    def test_named_gaps_are_told_by_their_names(self):
        # (a gap over an obstacle is paid as that obstacle: no row of spots ever has it)
        self.lines(more={"spots_landed": {"1": 30, "2": 9, "3": 4}, "gaps": {"Small": 3}})
        res, text = merge.lines(self.d, L, S, self.o, 8)
        self.assertEqual(sorted(q["name"] for q in res["never_landed"]), ["Kerb", "Pole", "gap Big"])
        self.assertEqual((res["gaps_landed"], res["gap_names"]), (1, 2))
        self.assertIn("gaps landed: 1 of 2", "\n".join(text))
        # ... landed, and in a line only when a line has it
        self.assertEqual([(q["name"], q["landed"]) for q in res["landed_but_in_no_line"]], [("gap Small", 6)])

        def named(name):
            f = os.path.join(self.d, "lines_%s_%s_v77aa_0of2_r0.json.gz" % (L, S))
            d = json.loads(gzip.open(f, "rt").read())
            d["lines"][0]["tricks"][0]["name"] = name
            d["lines"][0]["ticks"] = 1
            with gzip.open(f, "wt") as g:
                json.dump(d, g)
        named("Kickflip, Small to Boardslide")
        res, text = merge.lines(self.d, L, S, self.o, 8)
        self.assertEqual(res["landed_but_in_no_line"], [])

    def test_gaps_of_older_rows_are_read_from_the_names_of_tricks(self):
        self.lines(more={"spots_landed": {"1": 30, "2": 9, "3": 4}, "names": {"Boardslide": 60, "Kickflip, Small": 2, "Ollie, Small to Boardslide": 1, "Big": 4}})
        res, text = merge.lines(self.d, L, S, self.o, 8)
        self.assertEqual((res["gaps_landed"], res["gap_names"]), (2, 2))
        self.assertEqual(res["gap_times"], {"Big": 8, "Small": 6})
        self.assertEqual(sorted(q["name"] for q in res["never_landed"]), ["Kerb", "Pole"])

    def test_a_gap_listed_twice_is_one(self):
        self.lines(more={"spots_landed": {"1": 30, "2": 9, "3": 4}, "gaps": {"Big": 3}})
        f = os.path.join(self.d, "places_%s_%s_v77aa.json" % (L, S))
        p = json.load(open(f))
        p["spots"]["10001"] = dict(p["spots"]["10000"], ways={"gap": 4})
        p["gaps"] = ["Big", "Big"]
        json.dump(p, open(f, "w"))
        res, text = merge.lines(self.d, L, S, self.o, 8)
        self.assertEqual((res["gaps_landed"], res["gap_names"], res["asked_for"]), (1, 1, 10))
        self.assertEqual(sorted(q["name"] for q in res["never_landed"]), ["Kerb", "Pole"])

    def test_jitter_shares(self):
        self.lines()

        def row(key, i, cover, exact, same, line, tricks, shift, fragile, practised):
            h = {"plain": 0, "steered": 1, "sight": 2}
            return {"key": key, "i": i, "cover": cover, "exact": exact, "seq": [1, 2, 3], "value": 500, "ticks": 900, "secs": 7, "spawn": 0, "kinds": ["grind", "flip"], "names": ["a", "b"], "tricks": tricks,
                    **{"random_" + m: [same[k], 20] for m, k in h.items()}, **{"line_" + m: [line[k], 20] for m, k in h.items()}, **{"tricks_" + m: [same[k] * tricks, 20 * tricks] for m, k in h.items()},
                    "shift": shift, "fragile": fragile, "broke_on": {"b": 5}, "whys": {"air instead of grind": 20 - same[2]}, "breaks": {"fell: Hung up": 20 - line[2]}, **({"practised": practised} if practised else {})}
        sh = {"-0.10": {"plain": [0, 0, 1], "steered": [1, 1, 2], "sight": [1, 1, 2]}, "+0.10": {"plain": [1, 1, 2], "steered": [1, 1, 2], "sight": [1, 1, 2]}}
        no = {"-0.10": {"plain": [0, 0, 1], "steered": [0, 0, 1], "sight": [0, 1, 1]}, "+0.10": {"plain": [0, 0, 1], "steered": [1, 1, 2], "sight": [1, 1, 2]}}
        pr = {"random_sight": [14, 20], "line_sight": [18, 20], "tricks_sight": [30, 40], "shift": {"-0.10": {"sight": [1, 1, 2]}, "+0.10": {"sight": [1, 1, 2]}}, "whys": {"air instead of grind": 6}, "breaks": {"fell: Hung up": 2},
              "fragile": {"grind": [20, 18], "flip": [18, 14]}, "broke_on": {}, "half": [10, 10],
              # (as find_lines.gd has written it: what went wrong first, and no names of its own)
              "tricks": 2, "first_sight": [[1, "AIR", "fell: Hung up", 80, 3], [1, "AIR", "fell: Hung up", 90, 5]],
              "windows": {"POP up|grind": {"n": 4, "same": {"-12": 1, "-6": 2, "6": 4, "12": 4}, "up": {"-12": 2, "-6": 3, "6": 4, "12": 4}, "why": {"early: air instead of grind": 2}},
                          "LOCK up|grind": {"n": 4, "same": {"-12": 4, "-6": 4, "6": 4, "12": 4}, "up": {"-12": 4, "-6": 4, "6": 4, "12": 4}, "why": {}}}}
        rows = [row("1>2>3", 0, True, True, (5, 15, 16), (6, 16, 18), 2, sh, {"grind": [20, 20], "flip": [20, 15]}, pr),
                row("2>1>3", 1, False, False, (5, 5, 5), (5, 6, 8), 1, no, {"grind": [20, 5]}, None)]
        rows[0]["bars"] = [30, 4, 0.1163]
        put(self.d, "jitter_%s_%s_v77aa_0of1.jsonl" % (L, S), rows)
        # (an older kind of result beside it is not read)
        put(self.d, "jitter_%s_%s_v0aaa_0of1.jsonl" % (L, S), [{"key": "x", "random_steered": [1, 20]}])
        os.utime(os.path.join(self.d, "jitter_%s_%s_v0aaa_0of1.jsonl" % (L, S)), (1, 1))
        res, text = merge.jitter(self.d, L, S, self.o)
        self.assertEqual(res["lines"], 2)
        self.assertEqual(res["replayed_exactly"], 1)
        self.assertEqual(res["bars_from_over_10_cm"], {"locks_on_bars": 30, "from_10_to_12_cm": 4, "most": 0.116})
        self.assertIn("on bars: 30 locks in the shaken plays, 4 of them from between 0.10 and 0.12 m over the bar (a truck on it first; told, not judged), at most 0.116 m", "\n".join(text))
        self.assertAlmostEqual(res["same"]["steered"], 20 / 40.0)
        self.assertAlmostEqual(res["same"]["plain"], 10 / 40.0)
        self.assertAlmostEqual(res["same"]["sight"], 21 / 40.0)
        self.assertAlmostEqual(res["line"]["sight"], 26 / 40.0)
        self.assertEqual(res["lines_that_land_mostly"], [1, 2])
        self.assertEqual(res["lines_that_land_mostly_by_the_clock"], [1, 2])
        self.assertIn("more than half of their plays: 1 of 2 (50%) by place, 1 of 2 (50%) by the clock", "\n".join(text))
        self.assertAlmostEqual(res["kinds"]["grind"]["share"], 25 / 40.0)
        self.assertEqual(list(res["kinds"])[0], "grind")        # the most fragile first
        self.assertAlmostEqual(res["shift"]["-0.10"]["steered"]["same"], 0.5)
        self.assertAlmostEqual(res["shift"]["-0.10"]["sight"]["line"], 1.0)
        self.assertEqual(res["breaks"]["fell: Hung up"], 2 + 12)
        self.assertEqual(res["practised"]["lines"], 1)
        self.assertAlmostEqual(res["practised"]["line"], 0.9)
        self.assertEqual(res["practised"]["lines_that_land_mostly"], [1, 1])
        self.assertEqual(res["practised"]["worst"][0]["first"][0], {"trick": "b", "no": 2, "of": 2, "state": "AIR", "what": "fell: Hung up", "n": 2, "tick": 85.0})
        q = res["practised"]["first_wrong"][0]
        self.assertEqual((q["kind"], q["tricks"], q["key"], q["play"]), ("flip", [("b", 2)], "1>2>3", 3))
        self.assertEqual(list(res["windows"])[0], "POP up|grind")       # the tightest first
        self.assertAlmostEqual(res["windows"]["POP up|grind"]["up"]["-12"], 0.5)
        told = "\n".join(text)
        self.assertIn("1 of 2", told)
        self.assertIn("POP up", told)

    def test_the_fixed_set(self):
        self.lines()

        def row(key, i, how, steered, sight, still):
            if not how:
                return {"key": key, "i": i, "cover": False, "seq": [1, 2, 3], "secs": 8.0, "again": "", "why": "by place: fell: Hung up; by plan: move 3 of 6 (grind)"}
            return {"key": key, "i": i, "cover": i % 2 == 0, "seq": [1, 2, 3], "secs": 8.0, "again": how, "exact": how == "by tape", "value": 500, "ticks": 900, "still": {"steered": still, "sight": 1}, "tricks": 3, "kinds": ["grind"], "names": ["a", "b", "c"],
                    "random_steered": [steered, 20], "random_sight": [sight, 20], "line_steered": [steered, 20], "line_sight": [sight, 20], "tricks_steered": [30, 60], "tricks_sight": [30, 60], "shift": {}, "fragile": {"grind": [20, 10]}, "broke_on": {"a": 10},
                    "whys": {"air instead of grind": 10}, "breaks": {"an obstacle was missed": 20 - sight}, "windows": {"POP up|grind": {"n": 2, "same": {"-12": 0, "-6": 1, "6": 2, "12": 2}, "up": {"-12": 1, "-6": 1, "6": 2, "12": 2}, "why": {"early: air instead of grind": 2}}},
                    "first_sight": [[0, "AIR", "no grind: land", 400 + k, k] for k in range(20 - sight - 2)] + [[0, "RIDE", "fell: Hung up", 90, 19]] * 2, "first_steered": [[0, "AIR", "no grind: land", 300]] * (20 - steered),
                    "practised": {"random_sight": [sight, 20], "line_sight": [min(20, sight + 4), 20], "tricks_sight": [30, 60], "line_steered": [steered + 1, 20], "random_steered": [steered, 20], "tricks_steered": [30, 60], "shift": {}, "whys": {}, "breaks": {"fell: Hung up": 1}, "fragile": {"grind": [20, 15]}, "broke_on": {}, "half": [0, 0], "names": ["a", "b", "c"], "tricks": 3, "kinds": ["grind"], "first_sight": [[0, "RIDE", "fell: Hung up", 91, 3]],
                                  "windows": {"POP up|grind": {"n": 2, "same": {"-12": 2, "-6": 2, "6": 2, "12": 2}, "up": {"-12": 2, "-6": 2, "6": 2, "12": 2}, "why": {}}}}}
        rows = [row("a", 0, "by tape", 2, 4, 1), row("b", 1, "by place", 10, 12, 0), row("c", 2, "by plan", 14, 16, 1), row("d", 3, "", 0, 0, 0)]
        rows = [dict(r, of={"sure": 6, "left": 1.0, "each": 12, "commit": "abc"}) for r in rows]
        put(self.d, "jitter_%s_%s_v5e70_0of1.jsonl" % (L, S), rows)
        res, text = merge.jitter(self.d, L, S, self.o)
        self.assertEqual(res["lines"], 3)
        self.assertEqual(res["again"], {"by tape": 1, "by place": 1, "by plan": 1, "dropped": 1})
        # (a line that no longer lands unmoved is one of the set all the same: it lands in none of its plays)
        self.assertEqual(res["set"], 4)
        self.assertEqual(res["lines_that_land_mostly"], [2, 4])
        self.assertEqual(res["lines_that_land_mostly_by_the_clock"], [1, 4])
        self.assertAlmostEqual(res["line"]["sight"], (4 + 12 + 16) / 80.0)
        self.assertAlmostEqual(res["line"]["steered"], (2 + 10 + 14) / 80.0)
        self.assertAlmostEqual(res["median_line"]["steered"], 0.3)
        self.assertAlmostEqual(res["median_line"]["sight"], 0.4)
        self.assertEqual(res["chosen"], {"sure": 6, "left": 1.0, "each": 12, "commit": "abc"})
        self.assertEqual(res["still"], {"steered": [2, 3], "sight": [3, 3]})
        self.assertEqual(res["windows"]["POP up|grind"]["n"], 6)
        told = "\n".join(text)
        self.assertIn("dropped 1", told)
        self.assertIn("the middle line lands in 40.0%", told)
        self.assertIn("2 of 4 (50%) by place, 1 of 4 (25%) by the clock", told)
        self.assertIn("6 of 6 with their own presses moved by up to 0.1 s", told)
        self.assertIn("1.0 s of the line's time left", told)
        # the worst first, with what goes wrong first
        w = res["worst"]
        self.assertEqual([q["key"] for q in w], ["a", "b", "c"])
        self.assertEqual(w[0]["first"][0], {"trick": "a", "no": 1, "of": 3, "state": "AIR", "what": "no grind: land", "n": 14, "tick": 406.5})
        self.assertEqual(w[0]["first"][1]["what"], "fell: Hung up")
        self.assertIn("no grind: land", told)
        # what went wrong first over all of them, with a play to look at
        a = res["first_wrong"]
        self.assertEqual({k: a[0][k] for k in ("kind", "state", "what", "n", "lines", "key", "play")}, {"kind": "grind", "state": "AIR", "what": "no grind: land", "n": 14 + 6 + 2, "lines": 3, "key": "a", "play": 0})
        self.assertEqual((a[1]["what"], a[1]["n"], a[1]["play"]), ("fell: Hung up", 6, 19))
        self.assertIn("--key \"a\" --play 0", told)
        # and the same lines practised: by both readings, the windows of them on their own
        p = res["practised"]
        self.assertEqual(p["lines_that_land_mostly"], [2, 4])
        self.assertAlmostEqual(p["median_line"], 0.6)
        self.assertEqual(p["by_the_clock"]["lines_that_land_mostly"], [2, 4])
        self.assertAlmostEqual(p["by_the_clock"]["median_line"], 0.35)
        self.assertEqual(p["worst"][0]["key"], "a")
        self.assertIn("practised", told)
        self.assertIn("20 times a line", told)
        # (a row that has both: the windows of the line as it is are told, not those of the practised one)
        self.assertAlmostEqual(res["windows"]["POP up|grind"]["up"]["-12"], 0.5)
        self.assertAlmostEqual(p["windows"]["POP up|grind"]["up"]["-12"], 1.0)

    def test_lines_that_close(self):
        self.lines()

        def row(key, i, left, first):
            return {"key": key, "i": i, "cover": False, "seq": [1, 2, 3], "secs": 8.0, "again": "by tape", "exact": True, "value": 500, "ticks": 900, "still": {"steered": 1, "sight": 1}, "tricks": 3, "kinds": ["grind", "air", "flip"], "names": ["a", "b", "c"], "left": left,
                    "random_steered": [10, 20], "random_sight": [10, 20], "line_steered": [10, 20], "line_sight": [20 - len(first), 20], "tricks_steered": [30, 60], "tricks_sight": [30, 60], "shift": {}, "fragile": {"grind": [20, 10]}, "broke_on": {"a": 10},
                    "whys": {}, "breaks": {}, "windows": {}, "first_sight": first, "first_steered": []}
        rows = [row("a", 0, [9.0, 0.25, 1.4], [[1, "RIDE", "the line closed", 300, 0, 1, "the line closed"], [2, "RIDE", "the line closed", 500, 1, 2, "the line closed"], [2, "RIDE", "the line closed", 510, 2, 0, "air instead of grind"]]),
                # (late with the second: by the tape the third is due, what was the same is one)
                row("b", 1, [9.0, 0.45, 0.3], [[2, "RIDE", "the line closed", 400, 7, 1, "the line closed"], [0, "AIR", "fell: Hung up", 90, 9, 0, "fell: Hung up"], [2, "RIDE", "the line closed", 410, 11, 1, "another manual instead of that one"], [2, "AIR", "the line closed", 410, 12, 0, "air instead of grind"]])]
        put(self.d, "jitter_%s_%s_v5e71_0of1.jsonl" % (L, S), rows)
        res, text = merge.jitter(self.d, L, S, self.o)
        self.assertEqual(res["closed"], {"n": 6, "slow": 3, "tight": 2, "after": [{"what": "air instead of grind", "n": 2, "key": "a", "play": 2}, {"what": "another manual instead of that one", "n": 1, "key": "b", "play": 11}], "slow_at": {"key": "a", "play": 0}})
        told = "\n".join(text)
        self.assertIn("the line closed first in 6 plays", told)
        self.assertIn("in 3 of them everything before was as on the tape (2 where the tape itself had less than 0.5 s left; e.g. --key \"a\" --play 0)", told)
        self.assertIn("air instead of grind 2 (e.g. --key \"a\" --play 2)", told)
        # how near the lines are to closing as they are on their tapes
        self.assertEqual(res["left"], {"waits": 4, "under_0.3": 1, "under_0.5": 3, "under_1.0": 3})

    # ---- D

    def test_a_cheap_bot_is_found_and_a_poor_one_is_not(self):
        rows = []
        for s in range(3):
            for v, bank in enumerate([4, 6]):
                rows.append({"key": "varied|%d|%d" % (v, s), "bot": "varied", "bank": bank, "skill": 0.92, "at": "A", "seed": s, "total": 1000 * bank + s, "lines": 5, "falls": 1, "stumbles": 0, "tricks": 50, "names": 30, "kinds_90": 12, "by_name": {"x": [100, 2]}, "spots": 20, "radius": 40.0, "lost": 0, "gaps": 2, "secs": 121, "over": True, "top_speed": 9.0, "after_horn": 0, "fall_far": [1.0, 2.0], "gave_up": 0, "missed": 2, "stuck": 1, "best_line": 900, "best_mult": 5, "fix": "", "ms": 1})
            for name, total in (("ollies", 3000 + s), ("stand", 0), ("flips", 1500)):
                rows.append({"key": "%s|0|%d" % (name, s), "bot": name, "at": "B", "seed": s, "total": total, "lines": 1, "falls": 0, "stumbles": 0, "tricks": 90, "names": 1, "kinds_90": 1, "by_name": {"Ollie": [total, 90]}, "spots": 0, "radius": 6.0, "lost": 0, "gaps": 0, "secs": 121, "over": True, "top_speed": 7.4, "after_horn": 5 if name == "flips" else 0, "fall_far": [0, 0], "gave_up": 0, "missed": 0, "stuck": 0, "best_line": total, "best_mult": 1, "fix": "do this", "ms": 1})
        for k, total in enumerate((9000, 8000, 10000)):
            rows.append({"key": "line bot|%d|0" % k, "bot": "line bot", "bank": 6, "skill": 0.92, "at": "C%d" % k, "seed": 1, "total": total, "lines": 5, "falls": 1, "stumbles": 0, "tricks": 50, "names": 30, "kinds_90": 12, "by_name": {"x": [100, 2]}, "spots": 20, "radius": 40.0, "lost": 0, "gaps": 2, "secs": 121, "over": True, "top_speed": 9.0, "top_e": 8.5, "away": 3 if k == 1 else 0, "away_at": [1, 2, 3], "bad_up": [2, [4, 5, 6]] if k == 2 else [0, []], "wet": 12 if k == 0 else 0, "after_horn": 0, "fall_far": [1.0, 2.0], "gave_up": 0, "missed": 2, "stuck": 1, "best_line": 900, "best_mult": 5, "line": {"value": 7000, "spots": 9}, "fix": "", "ms": 1})
        for s in range(8):
            # skates round like the varied one, but ends his lines with a stumble: judged beside him, not as a cheap trick
            rows.append({"key": "stumble to bank|0|%d" % s, "bot": "stumble to bank", "bank": 5, "skill": 1.0, "at": "A", "seed": s, "total": 5500 + s, "lines": 9, "falls": 1, "stumbles": 8, "tricks": 50, "names": 30, "kinds_90": 12, "by_name": {"x": [100, 2]}, "spots": 20, "radius": 40.0, "lost": 0, "gaps": 2, "secs": 121, "over": True, "top_speed": 9.0, "after_horn": 0, "fall_far": [1.0, 2.0], "gave_up": 0, "missed": 2, "stuck": 1, "best_line": 900, "best_mult": 5, "fix": "", "ms": 1})
        for s in range(4):
            # jumps, but anywhere near a thing: somebody with poor timing is told for what he is, and judged like everybody
            rows.append(dict(rows[-1], key="poor timing, flicking|0|%d" % s, bot="poor timing, flicking", at="D", seed=s, total=4000 + 500 * s))
        for r in rows:
            if r["bot"] == "flips" and r["seed"] == 2:
                r["best"] = {"value": 7600, "mult": 5, "secs": 30.0, "tricks": 40, "of": {"plain ground": 1.0}, "top": [["Flip", 100, 0]]}
            if r["bot"] == "ollies":
                r["best"] = {"value": 2500 + r["seed"], "mult": 5, "secs": 30.0, "tricks": 40, "of": {"plain ground": 0.9, "grinds": 0.1}, "top": [["Ollie", 100, 0]]}
            if r["bot"] == "line bot":
                r["best"] = {"value": 7000, "mult": 9, "secs": 41.5, "tricks": 22, "of": {"grinds": 0.8, "gaps": 0.2}, "top": [["Kickflip to 50-50", 300, 4]]}
        put(self.d, "bots_%s_%s_v99ff_0of1.jsonl" % (L, S), rows)
        put(self.d, "evolve_%s_%s_v99ff_0of1.jsonl" % (L, S), [{"key": "0|1|0", "runs": 300, "history": [1, 2], "best": [{"way": "revert", "acts": 1, "bred": 900, "totals": [5000, 5100, 4900], "by_name": {"Revert": [5000, 100]}, "spots": 0, "radius": 5.0, "falls": 0, "kinds_90": 1}]}])
        res, text = merge.bots(self.d, L, S, self.o)
        self.assertEqual(res["runs"], len(rows))
        self.assertEqual(res["good"], 6001)
        self.assertEqual(res["line_bot"]["runs"], 3)
        self.assertEqual(res["line_bot"]["median"], 9000)
        self.assertEqual(res["line_bot"]["best"], 10000)
        self.assertEqual([b["bot"] for b in res["exploits"]], ["revert", "poor timing, flicking", "ollies"])
        self.assertEqual(res["poor_timing"], {"poor timing, flicking": {"runs": 4, "middle": 4500, "best": 5500, "share": 4500 / 6001.0}})
        self.assertIn("anywhere near a thing, no holders (judged like everybody): poor timing, flicking 4 runs, middle 4500 (75% of a good varied run), best 5500", "\n".join(text))
        # how many runs all that is from
        self.assertEqual(res["varied_all"], {"runs": 6, "middle": 4002})
        self.assertEqual(res["fewest"], {"runs": 3, "bot": "ollies"})
        self.assertIn("all the varied runs together: 6, middle 4002; of every other kind 3 runs or more (ollies 3)", "\n".join(text))
        rows_ = merge.glance({"bots": res})
        cell = [r for r in rows_ if r[0].startswith("no cheap way to score (40% of a good varied run")][0]
        self.assertEqual(cell[1], "NOT met")
        self.assertIn("a good varied run 6001 (6 varied runs); over it: revert 83% (3 runs, 1 kinds, 0 places), poor timing, flicking 75% (4 runs, 12 kinds, 20 places), ollies 50% (3 runs, 1 kinds, 0 places)", cell[2])
        # what each can do, and the players of little skill over all their places beside the varied middle
        t = {r["bot"]: r for r in res["bots"]}
        self.assertEqual((t["poor timing, flicking"]["level"], t["poor timing, flicking"]["low"]), (1, True))
        self.assertEqual((t["ollies"]["level"], t["ollies"]["low"]), (2, False))
        self.assertEqual((t["revert"]["level"], t["revert"]["low"]), (None, False))
        self.assertIn("no timing", t["poor timing, flicking"]["skill"])
        self.assertEqual([(q["bot"], q["runs"], q["middle"]) for q in res["low_skill"]], [("poor timing, flicking", 4, 4500), ("stand", 3, 0)])
        self.assertAlmostEqual(res["low_skill"][0]["share"], 4500 / 4002.0)
        self.assertIn("players of little skill, the middle run of all their places (not the best of them) beside the varied middle (4002): poor timing, flicking 4500 (112%, 4 runs at 1 places), stand 0 (0%, 3 runs at 1 places)", "\n".join(text))
        self.assertIn("%-34s  1  " % "poor timing, flicking", "\n".join(text))
        cell = [r for r in rows_ if r[0].startswith("players of little skill")][0]
        self.assertEqual(cell[1], "NOT met")
        self.assertIn("poor timing, flicking 112%", cell[2])
        self.assertAlmostEqual([b for b in res["exploits"] if b["bot"] == "ollies"][0]["share_of_lines"], 3001 / 9000.0)
        self.assertEqual(res["left_the_map"], [{"key": "line bot|1|0", "quarters_of_a_second": 3, "first_at": [1, 2, 3]}])
        self.assertEqual(res["stood_up_badly"], [{"key": "line bot|2|0", "times": 2, "first_at": [4, 5, 6]}])
        self.assertEqual(res["most_energy"]["m"], 8.5)
        self.assertEqual(res["in_the_water"], [{"key": "line bot|0|0", "quarters_of_a_second": 12}])
        self.assertEqual(res["fell_most"]["falls"], 1)
        self.assertEqual(res["exploits"][2]["total"], 3001)
        self.assertIn("do this", "\n".join(text))
        self.assertEqual(res["most_after_horn"]["points"], 5)
        # every kind: best, the run a tenth are better than, the middle one; and its dearest line taken apart
        k = {q["bot"]: q for q in res["kinds"]}
        self.assertEqual((k["ollies"]["best"], k["ollies"]["tenth"], k["ollies"]["middle"], k["ollies"]["runs"]), (3002, 3002, 3001, 3))
        self.assertEqual((k["line bot"]["best"], k["line bot"]["middle"]), (10000, 9000))
        self.assertEqual(k["varied"]["runs"], 6)
        self.assertEqual(k["revert"]["best"], 5100)
        self.assertEqual(k["ollies"]["line"]["value"], 2502)
        self.assertAlmostEqual(k["ollies"]["best_of_lines"], 3002 / 9000.0)
        self.assertEqual(k["flips"]["line"]["value"], 7600)
        # who ends lines with a stumble, beside who rolls on
        self.assertEqual(res["stumbling"], {"runs": 8, "median": 5503, "best": 5507, "varied": 6001, "stumbles": 8, "pays": False})
        # and what pays more than the best line that was found
        self.assertEqual(res["over_the_best_line"], {"value": 7000, "lines": [{"bot": "flips", "value": 7600, "key": "flips|0|2", "at": "B"}], "runs": []})
        self.assertIn("flips 7600", "\n".join(text))
        self.assertIn("7600: x5 in 30.0 s (253 a second), 40 tricks", "\n".join(text))
        self.assertIn("over 40% of the line bot's middle run (9000)", "\n".join(text))
        self.assertEqual(res["over_40_of_lines"], {c: ["poor timing, flicking", "revert"] for c in ("best", "tenth", "middle")})      # (who had the best run first)

    def test_what_every_bot_can_do_is_on_record(self):
        src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "tests", "prove", "lib", "bots.gd")).read()
        names = set()
        for c in ("FLATS", "ROUNDS", "CIRCUITS", "MASHERS", "HOLDERS", "POOR", "LINKERS", "TAPPERS", "OTHERS"):
            m = re.search(r"^const %s := \[(.*?)\]" % c, src, re.M | re.S)
            names |= set(re.findall(r'"([^"]+)"', m.group(1)))
        self.assertGreater(len(names), 55)
        for n in sorted(names | {"varied", "line bot"}):
            words, level, low = merge.skill_of(n)
            self.assertIn(level, (0, 1, 2, 3), n)
            self.assertGreater(len(words), 10, n)
            self.assertIs(low, level <= 1 or n in ("linker", "seeker"), n)
        # what nobody knows is told so
        self.assertEqual(merge.skill_of("something else")[1:], (None, False))

    def test_stumbling_on_purpose_is_only_judged_when_there_is_enough_of_it(self):
        def run(bot, s, total, stumbles):
            return {"key": "%s|0|%d" % (bot, s), "bot": bot, "bank": 5, "skill": 1.0, "at": "A", "seed": s, "total": total, "lines": 9, "falls": 1, "stumbles": stumbles, "tricks": 50, "names": 30, "kinds_90": 12, "by_name": {"x": [100, 2]}, "spots": 20, "radius": 40.0, "lost": 0, "gaps": 2, "secs": 121, "over": True, "top_speed": 9.0, "after_horn": 0, "fall_far": [1.0, 2.0], "gave_up": 0, "missed": 2, "stuck": 1, "best_line": 900, "best_mult": 5, "fix": "", "ms": 1}
        varied = [run("varied", s, 8000 + s, 1) for s in range(6)]
        for n, stumbles, total, pays, says in ((3, 6, 12000, None, "too few to say"), (9, 1, 12000, None, "too few to say"), (9, 4, 12000, True, "PAYS"), (9, 4, 8500, False, "does not pay")):
            name = "bots_%s_%s_v99ff_0of1.jsonl" % (L, S)
            put(self.d, name, varied + [run("stumble to bank", s, total + s, stumbles) for s in range(n)])
            res, text = merge.bots(self.d, L, S, self.o)
            self.assertIs(res["stumbling"]["pays"], pays, (n, stumbles, total))
            self.assertIn(says, "\n".join(text))

    # ---- what is met and what is not

    def test_at_a_glance_it_says_what_is_met_and_what_is_not(self):
        jit = {"lines": 40, "median_line": {"sight": 0.55, "steered": 0.52}, "lines_that_land_mostly": [22, 40], "lines_that_land_mostly_by_the_clock": [21, 40], "line": {"sight": 0.5, "steered": 0.3}}
        good = {
            "surfaces": {"complete": True, "runs": 900, "failed_runs": {"snap": 30, "eye jump": 2}, "runs_by_fps": {"30 fps": 300, "120 fps": 200, "hands still (any fps)": 400}, "totals": {"patches": 90, "reached": 70}},
            "edges": {"complete": True, "edges": 10, "verdicts": {"good": 9, "sometimes": 1}, "untried": [], "faults": [], "lock": {"dist_max": 0.09, "dist_95": 0.05, "deg_max": 44.0}},
            "lines": {"different_lines": 50, "asked_for": 37, "more_than_planned": True, "obstacles": 9, "obstacles_landed": 9, "gaps": 5, "gap_names": 3, "gaps_landed": 3},
            "jitter": jit, "lines as a person plans them": {"different_lines": 20, "sure": {"times": 6, "left": 1.0, "each": 12}}, "jitter of lines as a person plans them": jit,
            "bots": {"runs": 2000, "bred_runs": 100, "good": 4000, "low_skill": [{"bot": "linker", "share": 0.23, "middle": 900, "runs": 8, "places": 8}], "varied_all": {"runs": 36, "middle": 4000}, "exploits": [], "over_40_of_lines": {"best": [], "tenth": [], "middle": []}, "kinds": [{"bot": "line bot", "best_of_lines": 1.1, "best": 9900}, {"bot": "ollies", "best_of_lines": 0.1, "best": 900}], "line_bot": {"median": 9000}},
            "outs": {"times": 0}, "ways out": {"had": 0, "places": [1, 2], "hours": 9.0},
            "seen and solid": {"solid": {"samples": 9, "faults": []}, "drawn": {"samples": 8, "faults": []}},
            "wild": {"complete": True, "runs": 200, "hours": 6.7, "events": {}, "told": {"went through: 1.6 m": 3}, "falls": {"complete": True, "falls": 9000, "events": {}}, "walls": {"complete": True, "runs": 60000, "events": {}}, "session": {"complete": True, "runs": 60, "falls": {"n": 700}, "events": {}}, "stand": {"complete": True, "asked": 300, "places": 298, "stood": 298, "got_away": 298, "events": {}}},
        }
        rows = {r[0]: r for r in merge.glance(good)}
        self.assertTrue(all(r[1] in ("met", "told") for r in rows.values()), rows)
        for hands in ("by place", "by the clock"):
            r = rows["most planned lines land with every press up to 0.1 s off, pressed " + hands]
            self.assertIn("22 of 40 (55%) by place, 21 of 40 (53%) by the clock", r[2])
            # (which lines these are is said with it)
            self.assertIn("6 of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, and 1.0 s of the line's time left", r[2])
            self.assertIn("22 of 40", rows["most found lines land with every press up to 0.1 s off, pressed " + hands][2])
        # each of these has its own row, and it is enough for it to fail
        for c, name in (("through legs", "no surface can be passed through"), ("sunk", "no surface can be passed through"), ("held up", "nobody is stuck or held fast"), ("lock unasked", "nothing is done that nobody asked for"), ("went up a kerb", "nothing is done that nobody asked for"),
                        ("turned at once", "nothing stops, turns or holds down anybody who cannot see why"), ("turned in passing", "nothing stops, turns or holds down anybody who cannot see why"), ("stopped", "nothing stops, turns or holds down anybody who cannot see why"),
                        ("swallowed lip", "nothing stops, turns or holds down anybody who cannot see why"), ("lost the ground", "nothing stops, turns or holds down anybody who cannot see why")):
            q = json.loads(json.dumps(good))
            q["surfaces"]["failed_runs"][c] = 4000
            for r in merge.glance(q):
                self.assertEqual(r[1], "NOT met" if r[0] == name else "met", (c, r))
                if r[0] == name:
                    self.assertIn("%s 4000" % c, r[2])
        # one fault in each of them
        bad = json.loads(json.dumps(good))
        bad["surfaces"]["failed_runs"].update({"through board": 3, "sunk": 1, "stuck": 2, "went up a kerb": 1, "stopped": 5})
        bad["edges"]["verdicts"] = {"good": 8, "never": 1, "rarely": 1}
        bad["edges"]["faults"] = [{"fault": "pulled up or down in flight", "n": 2}]
        bad["bots"]["exploits"] = [{"bot": "flips", "share": 0.5, "total": 2000}]
        bad["bots"]["low_skill"] = [{"bot": "linker", "share": 0.4, "middle": 1600, "runs": 8, "places": 8}]
        bad["lines"].update(more_than_planned=False, obstacles_landed=8)
        for k in ("jitter", "jitter of lines as a person plans them"):
            bad[k]["lines_that_land_mostly"], bad[k]["lines_that_land_mostly_by_the_clock"] = [20, 40], [10, 40]
        bad["bots"]["over_40_of_lines"]["best"] = ["flips"]
        bad["ways out"]["had"] = 1
        bad["wild"]["events"] = {"went through: board": 1}
        bad["wild"]["stand"]["events"] = {"does not get away": 2}
        bad["seen and solid"]["drawn"]["faults"] = [{"who": "Bin [steel]", "m2": 1.0, "off": 0.5, "places": [{}]}]
        rows = merge.glance(bad)
        self.assertTrue(all(r[1] in ("NOT met", "told") for r in rows), rows)
        told = {r[0]: r[2] for r in rows}
        self.assertIn("beside the varied middle (4000): linker 40%", told["players of little skill score less than 40% of the one who skates round"])
        # nobody of little skill was tried: nothing is said of it
        none = json.loads(json.dumps(good))
        none["bots"]["low_skill"] = []
        self.assertEqual([r[1] for r in merge.glance(none) if r[0].startswith("players of little skill")], ["not run"])
        self.assertIn("through board 3", told["no surface can be passed through"])
        self.assertIn("never 1", told["every edge that should grind does"])
        # what is seen and what is solid
        for k in ("solid", "drawn"):
            q = json.loads(json.dumps(good))
            q["seen and solid"][k]["faults"] = [{"who": "plaza/Tree", "m2": 2.5, "off": 0.3, "places": [{}]}]
            row = {r[0]: r for r in merge.glance(q)}["what is seen is solid, and what is solid is seen"]
            self.assertEqual(row[1], "NOT met")
            self.assertIn("plaza/Tree 2.5 m2", row[2])
        # (a line that is drawn where nobody grinds it; a report made before lines were looked at says nothing about them)
        q = json.loads(json.dumps(good))
        q["seen and solid"]["lines"] = {"points": 900, "lines": 12, "most": 0.02, "faults": []}
        row = {r[0]: r for r in merge.glance(q)}["what is seen is solid, and what is solid is seen"]
        self.assertEqual(row[1], "met")
        self.assertIn("12 lines to grind", row[2])
        q["seen and solid"]["lines"]["faults"] = [{"who": "Pipe Coping", "m2": 3.2, "off": 0.06, "places": [{}]}]
        row = {r[0]: r for r in merge.glance(q)}["what is seen is solid, and what is solid is seen"]
        self.assertEqual(row[1], "NOT met")
        self.assertIn("Pipe Coping 3.2 m", row[2])
        # one that was only begun is not met, whatever it found; one that was not run is not run
        part = json.loads(json.dumps(good))
        part["surfaces"]["complete"] = False
        part["edges"] = None
        del part["bots"]
        rows = {r[0]: r for r in merge.glance(part)}
        self.assertEqual(rows["no surface can be passed through"][1], "NOT met")
        self.assertIn("not complete", rows["no surface can be passed through"][2])
        self.assertEqual(rows["every edge that should grind does"][1], "not run")
        self.assertEqual(rows["no cheap way to score (40% of what the best lines make)"][1], "not run")
        # and all that has been said of one place by the skating of C and D counts: off the map is off the map
        part = json.loads(json.dumps(good))
        part["outs"]["times"] = 2
        self.assertEqual({r[0]: r[1] for r in merge.glance(part)}["nobody gets out of the place"], "NOT met")
        # (nobody looked: that is not "nobody got out")
        part = json.loads(json.dumps(good))
        del part["ways out"]
        self.assertEqual({r[0]: r[1] for r in merge.glance(part)}["nobody gets out of the place"], "not run")
        part = json.loads(json.dumps(good))
        part["ways out"]["hours"] = 0.0
        self.assertEqual({r[0]: r[1] for r in merge.glance(part)}["nobody gets out of the place"], "not run")

    @staticmethod
    def wild_row(run, events=(), cells=((0, 0), (1, 0)), **more):
        b = base64.b64encode(gzip.compress(b"".join(struct.pack("<hh", *c) for c in cells))).decode()
        return dict({"run": run, "seed": 100003 + run, "ticks": 14400, "players": 4, "floor": 10, "events": list(events), "errors": 0, "ms": 2000, "again": [], "cells": b,
                     "seen": {"AIR": 9000, "RIDE": 5000, "BAIL": 400, "bail": 5, "respawn": 5, "land": 70, "lock": 3, "fps30": 4400, "fps60": 5000, "fps120": 5000}}, **more)

    @staticmethod
    def wild_event(check, at, tick=300, **more):
        return dict({"check": check, "at": at, "tick": tick, "was": "RIDE", "is": "RIDE", "events": "", "recent": ["280 push"], "v": [1, 0, 0], "up": [0, 1, 0], "tape": "H4s", "start": "AAA", "episode": {"fps": 30, "kind": "ride"}}, **more)

    @staticmethod
    def fall_chunk(i, faults=None, falls=100):
        return {"chunk": i, "chunks": 2, "patches": 20, "all_patches": 40, "falls": falls, "by": {"riding": falls - 40, "flung": 30, "off an edge": 10}, "skips": {"no room to ride": 3}, "faults": faults or {}, "ticks": 9000, "secs": 2.0, "errors": 0}

    def test_wild_players_are_told_by_what_went_wrong_and_where(self):
        E = self.wild_event
        put(self.d, "wild_%s_%s_v11aa_0of2.jsonl" % (L, S), [self.wild_row(9, [E("below the world", [0, -9, 0])])])
        os.utime(os.path.join(self.d, "wild_%s_%s_v11aa_0of2.jsonl" % (L, S)), (1, 1))          # (an older version of the programs)
        put(self.d, "wild_%s_%s_v22bb_0of2.jsonl" % (L, S), [self.wild_row(0, [E("went through: board", [4.2, 5.2, -41.4], hit="plaza/Gauge Pool"), E("went through: board", [4.3, 5.2, -41.4], 301, hit="plaza/Gauge Pool")]), self.wild_row(2, cells=((1, 0), (5, 5)))])
        put(self.d, "wild_%s_%s_v22bb_1of2.jsonl" % (L, S), [self.wild_row(1, [E("went through: board", [4.8, 5.2, -41.8], hit="plaza/Gauge Pool"), E("went through: 1.6 m", [47, 0.4, 5.6], hit="terrace/Arch"), E("lying: inside something", [18.6, 4.3, -27.6], was="BAIL", **{"is": "BAIL"}, why="Caught the ledge")])])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertEqual((res["runs"], res["complete"], res["cells"], res["floor"]), (3, False, 3, 10))
        self.assertAlmostEqual(res["hours"], 3 * 2 / 60.0)
        self.assertEqual(res["events"], {"lying: inside something": 1, "went through: board": 3})
        self.assertEqual(res["told"], {"went through: 1.6 m": 1})
        # one place: however often, in how many runs
        board = [q for q in res["places"] if q["check"] == "went through: board"]
        self.assertEqual([(q["n"], q["runs"], q["object"]) for q in board], [(3, 2, "plaza/Gauge Pool")])
        self.assertEqual(res["places"][0]["check"], "lying: inside something")                  # worst first
        self.assertIsNone(res["falls"])
        t = "\n".join(text)
        self.assertIn("WILD PLAYERS", t)
        self.assertIn("3 of 4 runs", t)
        self.assertIn("run 1 tick 300", t)
        self.assertIn("Caught the ledge", t)
        kept = [json.loads(l) for l in open(os.path.join(self.o, "wild_events.jsonl"))]
        self.assertEqual(len(kept), 5)
        self.assertTrue(all(k["tape"] and k["start"] and "run" in k for k in kept))             # all it takes to see one again
        self.assertIsNone(merge.wild(self.d, "zz", S, self.o))

    def test_falls_on_every_square_metre_are_told_beside_the_wild_players(self):
        ex = {"check": "below the world", "at": [1, -3, 2], "tick": 80, "start": {"kind": "riding", "pos": [1, 2, 3], "vel": [0, 0, 5]}, "exact": "AAA", "ny": 0.02, "over": 1.4, "why": "Proving"}
        f = {"below the world|basin/West Mouth|riding": {"check": "below the world", "object": "basin/West Mouth", "kind": "riding", "n": 3, "examples": [ex]},
             "lying: held up|basin/West Mouth|riding": {"check": "lying: held up", "object": "basin/West Mouth", "kind": "riding", "n": 2, "examples": [dict(ex, check="lying: held up")]}}
        put(self.d, "falls_%s_%s_v33cc_0of1.jsonl" % (L, S), [self.fall_chunk(0, f), self.fall_chunk(1, {k: f[k] for k in list(f)[:1]})])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertEqual((res["runs"], res["complete"]), (0, False))
        self.assertEqual((res["falls"]["falls"], res["falls"]["patches"], res["falls"]["complete"], res["falls"]["by"]["flung"]), (200, 40, True, 60))
        self.assertEqual(res["falls"]["events"], {"below the world": 6, "lying: held up": 2})
        self.assertEqual([(q["check"], q["object"], q["n"]) for q in res["falls"]["faults"]], [("below the world", "basin/West Mouth", 6), ("lying: held up", "basin/West Mouth", 2)])
        t = "\n".join(text)
        self.assertIn("FALLS", t)
        self.assertIn("200 falls", t)
        self.assertIn("basin/West Mouth", t)
        # at a glance: both have to have been looked at to the end, and nothing found
        row = lambda r: {q[0]: q for q in merge.glance({"wild": r})}["nobody goes through, into or under anything, however he plays or falls"]
        self.assertEqual(row(res)[1], "NOT met")
        self.assertIn("below the world 6", row(res)[2])
        whole = {"complete": True, "runs": 4, "hours": 0.1, "events": {}, "told": {}, "falls": {"complete": True, "falls": 9, "events": {}}, "walls": {"complete": True, "runs": 9, "events": {}}, "session": {"complete": True, "runs": 3, "falls": {"n": 30}, "events": {}}}
        self.assertEqual(row(whole)[1], "met")
        self.assertEqual(row(dict(whole, falls=None))[1], "NOT met")
        self.assertEqual(row(dict(whole, walls=None))[1], "NOT met")
        self.assertIn("LOCK at every wall not run", row(dict(whole, walls=None))[2])
        self.assertEqual(row(dict(whole, walls={"complete": False, "runs": 9, "events": {}}))[1], "NOT met")
        self.assertEqual(row(dict(whole, walls={"complete": True, "runs": 9, "events": {"across something": 2}}))[1], "NOT met")
        self.assertIn("across something 2", row(dict(whole, walls={"complete": True, "runs": 9, "events": {"across something": 2}}))[2])
        self.assertEqual(row(dict(whole, events={"below the world": 1}))[1], "NOT met")
        self.assertEqual(row(dict(whole, falls={"complete": False, "falls": 9, "events": {}}))[1], "NOT met")
        self.assertEqual({q[0]: q for q in merge.glance({})}["nobody goes through, into or under anything, however he plays or falls"][1], "not run")

    @staticmethod
    def wall_chunk(i, faults=None, runs=100, upright=20):
        return {"chunk": i, "chunks": 2, "patches": 20, "upright": upright, "all_patches": 40, "runs": runs, "by": {"along": 40, "at": 40, "from the ground": runs - 80, "in a slot": 6}, "walls": {"ride": 30, "plant": 25}, "ends": {"end": 20, "pop": 35},
                "slots": 2, "each": {str(i): "r.", str(i + 2): "|pR.."}, "skips": {"higher than anybody gets": 3}, "faults": faults or {}, "ticks": 9000, "secs": 2.0, "errors": 0}

    def test_walls_with_LOCK_are_told_beside_the_wild_players_and_the_falls(self):
        ex = {"check": "across something", "at": [1, 3, 2], "tick": 30, "start": {"kind": "along", "pos": [1, 2, 3], "vel": [0, 0, 5], "way": "pop", "after": 9}, "exact": "AAA", "hit": "bounds/Boundary wall"}
        f = {"across something|haulroad/Road Barriers|along, in a slot": {"check": "across something", "object": "haulroad/Road Barriers", "kind": "along, in a slot", "n": 3, "examples": [ex]},
             "out of the place|haulroad/Road Barriers|along, in a slot": {"check": "out of the place", "object": "haulroad/Road Barriers", "kind": "along, in a slot", "n": 1, "examples": [dict(ex, check="out of the place")]}}
        put(self.d, "walls_%s_%s_v44dd_0of1.jsonl" % (L, S), [self.wall_chunk(0, f)])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertFalse(res["walls"]["complete"])
        put(self.d, "walls_%s_%s_v44dd_0of1.jsonl" % (L, S), [self.wall_chunk(0, f), self.wall_chunk(1, {k: f[k] for k in list(f)[:1]})])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertEqual((res["runs"], res["complete"], res["falls"]), (0, False, None))
        self.assertEqual((res["walls"]["runs"], res["walls"]["complete"], res["walls"]["slots"], res["walls"]["by"]["along"], res["walls"]["got_on"]), (200, True, 4, 80, {"ride": 60, "plant": 50}))
        self.assertEqual(res["walls"]["events"], {"out of the place": 1, "across something": 6})
        self.assertEqual([(q["check"], q["object"], q["n"]) for q in res["walls"]["faults"]], [("out of the place", "haulroad/Road Barriers", 1), ("across something", "haulroad/Road Barriers", 6)])
        t = "\n".join(text)
        self.assertIn("LOCK AT EVERY WALL", t)
        self.assertIn("200 runs", t)
        self.assertIn("haulroad/Road Barriers", t)
        self.assertIn("across something 6", t)
        kept = [json.loads(l) for l in open(os.path.join(self.o, "wild_events.jsonl"))]
        self.assertTrue(any(k.get("wall") == "haulroad/Road Barriers" and k["exact"] for k in kept))
        # some of them only: not complete
        put(self.d, "walls_%s_%s_v44dd_0of1.jsonl" % (L, S), [self.wall_chunk(0), self.wall_chunk(1, upright=25)])
        self.assertFalse(merge.wild(self.d, L, S, self.o)[0]["walls"]["complete"])

    @staticmethod
    def session_row(run, events=(), players=2, **more):
        return dict({"run": run, "players": players, "seed": 100003 + run, "ticks": 14400, "pictures": 900, "body": "hero", "events": list(events), "errors": 0, "ms": 9000, "seen": {"BAIL": 400, "bail": 10, "respawn": 9},
                     "falls": {"n": 10, "by_himself": 5, "pop": 3, "waited": 1, "cut": 1, "far": 2, "longest": 7.5 if run == 0 else 5.0, "tenths": {"6": 3, "35": 3, "50": 2, "75": 1}, "off": {"0": 5, "12": 2}, "why": {"Hit the wall": 7, "Landed sideways": 3}, "far_by": {"in the water": 1, "on a slope": 1}, "far_at": [[1.0, 2.0, 3.0, "on a slope"]]}}, **more)

    @staticmethod
    def stood(i, kind="corner", fps=30, faults=(), end="got away", places=4, stood=True, **more):
        return {"i": i, "kind": kind, "fps": fps, "level": L, "sim": S, "places": places, "stood": stood, "yaw": [721.0, -721.0] if stood else [0.0, 0.0], "moved": 0.02, "away": 1.6, "away_t": 1.4, "end": end, "phase": "push", "ticks": 900,
                "faults": list(faults), "drawn": 0, "hands": "W", "errors": 0, "exact": "AAA", **more}

    def test_who_stands_still_is_told_beside_the_wild_players(self):
        """play's standing (Nov 28): nothing goes through anything when he turns on the spot, and he gets away: prove_stand.gd."""
        f = [{"check": "through board", "tick": 400, "phase": "turn 1", "object": "hall/Wall", "pos": [1, 2, 3]}]
        put(self.d, "stand_%s_%s_v5555_0of1.jsonl" % (L, S), [self.stood(0), self.stood(1, "wall", 60), self.stood(2, "kerb top", 120, f, end="did not get away")])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertFalse(res["stand"]["complete"])
        put(self.d, "stand_%s_%s_v5555_0of1.jsonl" % (L, S), [self.stood(0), self.stood(1, "wall", 60), self.stood(2, "kerb top", 120, f, end="did not get away"), {"i": 3, "kind": "open", "fps": 0, "skip": "no place of this kind found", "places": 4, "level": L, "sim": S, "errors": 0}])
        res, text = merge.wild(self.d, L, S, self.o)
        q = res["stand"]
        self.assertTrue(q["complete"])
        self.assertEqual((q["places"], q["stood"], q["got_away"], q["skipped"]), (3, 3, 2, 1))
        self.assertEqual(q["by"], {"corner": 1, "kerb top": 1, "wall": 1})
        self.assertEqual(q["fps"], {"30": 1, "60": 1, "120": 1})
        self.assertEqual(q["events"], {"through board": 1, "did not get away": 1})
        t = "\n".join(text)
        self.assertIn("STANDING STILL", t)
        self.assertIn("3 places", t)
        self.assertIn("through board 1", t)
        self.assertIn("did not get away 1", t)
        self.assertIn("hall/Wall", t)
        row = lambda r: {x[0]: x for x in merge.glance({"wild": r})}["whoever stands still turns on the spot and gets away, and nothing goes through anything"]
        self.assertEqual(row(res)[1], "NOT met")
        good = dict(res, stand=dict(q, events={}, faults=[]))
        self.assertEqual(row(good)[1], "met")
        self.assertEqual(row(dict(good, stand=None))[1], "not run")

    def test_players_in_the_games_own_session_are_told_beside_the_wild_ones(self):
        E = lambda check, at, **k: self.wild_event(check, at, **dict({"downs": [[300, 1, 2, 3]], "why": "Hit the wall"}, **k))
        put(self.d, "session_%s_%s_v55ee_0of2.jsonl" % (L, S), [self.session_row(0, [E("got up: no way there", [4.0, 0, 1.0], hit="plaza/Wall"), E("body: went through", [4.0, 0, 1.0], part="chest", hit="plaza/Wall"), E("went through: 1.6 m", [9, 0, 9], hit="plaza/Arch")])])
        res, text = merge.wild(self.d, L, S, self.o)
        self.assertFalse(res["session"]["complete"])
        put(self.d, "session_%s_%s_v55ee_1of2.jsonl" % (L, S), [self.session_row(1, [E("got up: no way there", [4.5, 0, 1.0], hit="plaza/Wall")])])
        res, text = merge.wild(self.d, L, S, self.o)
        q = res["session"]
        self.assertEqual((res["runs"], res["falls"], q["runs"], q["complete"], q["ticks"], q["pictures"], q["body"]), (0, None, 2, True, 28800, 1800, ["hero"]))
        self.assertEqual((q["falls"]["n"], q["falls"]["by_himself"], q["falls"]["pop"], q["falls"]["waited"], q["falls"]["far"], q["falls"]["longest"]), (20, 10, 6, 2, 4, 7.5))
        self.assertEqual(q["events"], {"body: went through": 1, "got up: no way there": 2})
        self.assertEqual(q["told"], {"went through: 1.6 m": 1})
        self.assertEqual([(x["check"], x["object"], x["n"], x["runs"]) for x in q["places"]], [("body: went through", "plaza/Wall", 1, 1), ("got up: no way there", "plaza/Wall", 2, 2), ("went through: 1.6 m", "plaza/Arch", 1, 1)])
        self.assertEqual(q["down"], {"middle": 3.5, "most_of_them": 7.5})
        self.assertEqual(q["off"], {"middle": 0.0, "most_of_them": 1.2})
        t = "\n".join(text)
        self.assertIn("IN THE GAME'S OWN SESSION", t)
        self.assertIn("2 of 2 runs", t)
        self.assertIn("20 falls", t)
        self.assertIn("up by himself 10, by POP 6, after 7.5 s 2", t)
        self.assertIn("put back somewhere else 4 (in the water 2, on a slope 2)", t)
        self.assertIn("fell: Hit the wall 14, Landed sideways 6", t)
        self.assertEqual(q["far_at"], [[1.0, 2.0, 3.0, "on a slope"], [1.0, 2.0, 3.0, "on a slope"]])
        self.assertIn("got up: no way there 2", t)
        self.assertIn("plaza/Wall", t)
        kept = [json.loads(l) for l in open(os.path.join(self.o, "wild_events.jsonl"))]
        self.assertTrue(any(k.get("session") and k["downs"] for k in kept))
        # at a glance: it has to have been looked at to the end, and nothing found
        name = "nobody goes through, into or under anything, however he plays or falls"
        row = lambda r: {x[0]: x for x in merge.glance({"wild": r})}[name]
        whole = {"complete": True, "runs": 4, "hours": 0.1, "events": {}, "told": {}, "falls": {"complete": True, "falls": 9, "events": {}}, "walls": {"complete": True, "runs": 9, "events": {}}, "session": {"complete": True, "runs": 3, "falls": {"n": 30}, "events": {}}}
        self.assertEqual(row(whole)[1], "met")
        self.assertIn("30 falls with the body, in the game's own session: none", row(whole)[2])
        self.assertEqual(row(dict(whole, session=None))[1], "NOT met")
        self.assertIn("in the game's own session not run", row(dict(whole, session=None))[2])
        self.assertEqual(row(dict(whole, session=dict(whole["session"], complete=False)))[1], "NOT met")
        self.assertEqual(row(dict(whole, session=dict(whole["session"], events={"body: went through": 1})))[1], "NOT met")

    def test_what_is_seen_and_what_is_solid_is_read_for_the_same_level_only(self):
        json.dump({"level": L, "solid": {"faults": []}, "drawn": {"faults": []}}, open(os.path.join(self.o, "drawn_%s.json" % L), "w"))
        open(os.path.join(self.o, "drawn_%s.txt" % L), "w").write("SEEN AND SOLID  level\nfine\n")
        res, text = merge.drawn(self.o, L)
        self.assertEqual(text, ["SEEN AND SOLID  level", "fine"])
        self.assertEqual(res["level"], L)
        self.assertIsNone(merge.drawn(self.o, "other"))
        # (every picture and every kind of looking has its own report, the newest is told)
        for k, (pic, at) in enumerate([("aaaa_v11", 2000000000), ("bbbb_v22", 2000000100), ("cccc_v22", 2000000050)]):
            f = os.path.join(self.o, "drawn_%s_%s" % (L, pic))
            json.dump({"level": L, "n": k, "solid": {"faults": []}, "drawn": {"faults": []}}, open(f + ".json", "w"))
            open(f + ".txt", "w").write("SEEN AND SOLID  %s\n" % pic)
            os.utime(f + ".json", (at, at))
        res, text = merge.drawn(self.o, L)
        self.assertEqual((res["n"], text), (1, ["SEEN AND SOLID  bbbb_v22"]))

    def test_the_fixed_sets_of_lines_played_on_the_same_simulation_are_told_at_a_glance(self):
        d = os.path.join(self.t.name, "windows")
        os.makedirs(d)
        # (reports made before: what was dropped was not counted in them)
        one = {"level": L, "sim": S, "lines": 59, "again": {"by tape": 59, "dropped": 32}, "median_line": {"sight": 0.35, "steered": 0.1}, "lines_that_land_mostly": [14, 59], "lines_that_land_mostly_by_the_clock": [10, 59], "line": {"sight": 0.4, "steered": 0.2}, "plays": [20]}
        for name, q in (("2026-11-25_1400_abc", dict(one, sim="old")), ("2026-11-25_1500_abc", dict(one, lines_that_land_mostly=[1, 59])), ("2026-11-25_1600_abc", one),
                        ("20261125_170000_abc_planned_f00d+-ab12cd", dict(one, lines_that_land_mostly=[40, 59], lines_that_land_mostly_by_the_clock=[30, 59], median_line={"sight": 0.7, "steered": 0.55}))):
            json.dump(q, open(os.path.join(d, name + ".json"), "w"))
            time.sleep(0.02)
        with gzip.open(os.path.join(self.t.name, "jitter_set_planned_f00d+-ab12cd.json.gz"), "wt") as f:
            json.dump({"commit": "f00d", "sure": 6, "lines": []}, f)
        sets = merge.sets_of(d, L, S)
        self.assertEqual({k: v["lines_that_land_mostly"] for k, v in sets.items()}, {"found": [14, 91], "planned": [40, 91]})
        self.assertEqual(sets["planned"]["lines_that_land_mostly_by_the_clock"], [30, 91])
        rows = {r[0]: r for r in merge.glance({}, sets)}
        for hands in ("by place", "by the clock"):
            f, p = rows["most of the fixed set of found lines land with every press up to 0.1 s off, pressed " + hands], rows["most of the fixed set of planned lines land with every press up to 0.1 s off, pressed " + hands]
            self.assertEqual((f[1], p[1]), ("NOT met", "NOT met"))
            self.assertIn("14 of 91 (15%) by place, 10 of 91 (11%) by the clock", f[2])
            self.assertIn("32 of the 91 no longer land unmoved and count as not landed", f[2])
            # 40 of 59 would be most of them; it is 40 of 91
            self.assertIn("40 of 91 (44%) by place, 30 of 91 (33%) by the clock", p[2])
            self.assertIn("6 of 6 with their own presses moved by up to 0.1 s", p[2])
            self.assertNotIn("the middle line", p[2])        # (that of those that were left)
        # as they are made now
        json.dump(dict(one, set=91, chosen={"sure": 6, "left": 1.0, "each": 12, "commit": "abc"}, again={"by tape": 71, "dropped": 20}, lines_that_land_mostly=[47, 91], lines_that_land_mostly_by_the_clock=[40, 91], median_line={"sight": 0.55, "steered": 0.4}), open(os.path.join(d, "20261126_170000_abc_planned.json"), "w"))
        rows = {r[0]: r for r in merge.glance({}, merge.sets_of(d, L, S))}
        p = [rows["most of the fixed set of planned lines land with every press up to 0.1 s off, pressed " + hands] for hands in ("by place", "by the clock")]
        self.assertEqual([r[1] for r in p], ["met", "NOT met"])
        self.assertIn("47 of 91 (52%) by place, 40 of 91 (44%) by the clock", p[0][2])
        self.assertIn("the middle line lands in 55% by place, 40% by the clock", p[0][2])
        self.assertIn("1.0 s of the line's time left", p[0][2])
        self.assertIn("20 of the 91 no longer land unmoved and count as not landed", p[0][2])
        self.assertFalse([k for k in rows if "the game's help" in k])
        # ... and with hands that went through the game's help, as a player's do: rows of their own, those of the hands alone stay as they are
        helped = dict(one, set=91, again={"by tape": 91, "dropped": 0}, lines_that_land_mostly_by_the_clock=[46, 91])
        json.dump(dict(helped, lines_that_land_mostly=[60, 91]), open(os.path.join(d, "20261126_180000_abc_planned_help.json"), "w"))
        json.dump(dict(helped, lines_that_land_mostly=[20, 91]), open(os.path.join(d, "20261126_180000_abc_found_help.json"), "w"))
        sets = merge.sets_of(d, L, S)
        self.assertEqual({k: v["lines_that_land_mostly"][0] for k, v in sets.items()}, {"found": 14, "planned": 47, "planned, hands through the game's help": 60, "found, hands through the game's help": 20})
        rows = {r[0]: r for r in merge.glance({}, sets)}
        q = lambda kind, hands, more: rows["most of the fixed set of %s lines land with every press up to 0.1 s off, pressed %s%s" % (kind, hands, more)]
        more = ", hands through the game's help"
        self.assertEqual([q(k, h, more)[1] for k in ("planned", "found") for h in ("by place", "by the clock")], ["met", "met", "NOT met", "met"])
        self.assertIn("60 of 91", q("planned", "by place", more)[2])
        self.assertEqual(q("planned", "by place", "")[2], p[0][2])

    def test_where_somebody_was_who_should_not_be_is_told_place_by_place(self):
        one = {"kind": "off the map", "at": [10.0, 5.0, 60.0], "v": [1, 2, 3], "state": "AIR", "tick": 300, "start": {}, "tape": "xx", "key": "search 0"}
        put(self.d, "outs_%s_%s_v55aa_0of2.jsonl" % (L, S), [one, dict(one, at=[10.8, 5.2, 60.5]), dict(one, kind="under water", at=[0, -3, 70], state="RIDE")])
        put(self.d, "outs_%s_%s_v66bb_1of2.jsonl" % (L, S), [dict(one, at=[-40.0, 3.0, 0.0], key="varied|1|0")])
        res, text = merge.outs(self.d, L, S, self.o)
        self.assertEqual([(q["kind"], q["n"]) for q in res["places"]], [("off the map", 2), ("off the map", 1), ("under water", 1)])
        self.assertEqual(res["places"][0]["example"]["tape"], "xx")
        self.assertIn("off the map", "\n".join(text))
        self.assertIsNone(merge.outs(self.d, "zz", S, self.o))

    def test_every_way_out_is_told_with_the_least_speed_for_it_and_the_most_anybody_had_there(self):
        def ex(at, pos, least, needs, over=0.0):
            return {"fault": {"check": "got out", "tick": 50, "at": "(%f, %f, %f)" % at, "least": least, "needs": needs, "began": 11.5, "over": over},
                    "run": {"kind": "ride", "pos": "(%f, %f, %f)" % pos, "vel": "(0, 0, 3)", "up": "(0, 1, 0)", "fwd": "(0, 0, 1)", "seed": 7, "tape": [[0, 0, 0, 0]], "mode": "over", "fps": 120}}
        f = {"check": "got out", "object": "plaza/Wall", "state": "AIR>AIR", "n": 4, "kinds": {"out over 120": 4},
             "examples": [ex((-30, 6, 0), (-28, 0, 0), 10.0, 5.1), ex((20, 6, 0), (18, 0, 0), 9.0, 4.1), ex((21, 6, 1), (18, 0, 1), 8.0, 3.3), ex((60, 6, 1), (58, 4, 1), 1.0, 4.1, 4.0)]}
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [chunk(0, {"k": f}, {"got out": {"out over 120": 4}}), chunk(1)])
        # (two metre cells: the most speed and height together that anybody had in each)
        put(self.d, "reach_%s_%s_v77aa_0of2.jsonl" % (L, S), [{"secs": 3600.0, "cells": [[9, 0, 3.5], [9, 1, 2.0]]}])
        put(self.d, "reach_%s_%s_v88bb_1of2.jsonl" % (L, S), [{"secs": 1800.0, "cells": [[9, 0, 3.6], [-14, 0, 1.0]]}])
        res, text = merge.ways(self.d, L, S, self.o)
        q = res["places"]
        self.assertEqual([p["n"] for p in q], [2, 1, 1])
        self.assertAlmostEqual(q[0]["needs"], 3.3)
        self.assertAlmostEqual(q[0]["most"], 3.6)
        self.assertTrue(q[0]["had"])
        self.assertAlmostEqual(q[1]["most"], 1.0)
        self.assertFalse(q[1]["had"])
        self.assertIsNone(q[2]["most"])
        self.assertAlmostEqual(q[2]["over"], 4.0)
        self.assertAlmostEqual(res["hours"], 1.5)
        told = "\n".join(text)
        self.assertIn("1 of 3 places", told)
        self.assertIn("begins 4.0 m over", told)
        self.assertEqual(res["had"], 1)
        self.assertEqual(res["searched"], [])
        self.assertIn("not looked for on purpose", told)
        # ... and what came of it where somebody was sent there on purpose (prove_escape.gd): found or not, in how many tries
        for k, (at, outs_) in enumerate((("20.0,6.0,0.0", 0), ("-30.0,6.0,0.0", 3))):
            os.makedirs(os.path.join(self.d, "escape_%d" % k))
            put(self.d, "escape_%d/escape_search_%s_%s_vabcd_0of1.jsonl" % (k, L, S), [{"at": at, "tries": 1200, "on": [1] * (outs_ if r == 1 else 0), "best": 0.8 - 0.1 * r if outs_ == 0 else 0.0, "round": r} for r in range(2)])
        put(self.d, "escape_0/escape_search_%s_%s_vabcd_0of1.jsonl" % (L, "other"), [{"at": "20.0,6.0,0.0", "tries": 1200, "on": [1], "best": 0.0, "round": 0}])
        res, text = merge.ways(self.d, L, S, self.o)
        self.assertEqual([(x["at"], x["tries"], x["out"]) for x in res["searched"]], [([-30.0, 6.0, 0.0], 2400, 3), ([20.0, 6.0, 0.0], 2400, 0)])
        self.assertAlmostEqual(res["searched"][1]["nearest"], 0.7)
        told = "\n".join(text)
        self.assertIn("FOUND: 3 of 2400 tries at (-30.0, 6.0, 0.0)", told)
        self.assertIn("not found in 2400 tries at (20.0, 6.0, 0.0), the nearest 0.70 m short", told)
        # (which of the places are worth it: those that somebody had what it takes for and that nobody was sent to yet)
        self.assertEqual(merge.to_search(res), [])
        self.assertEqual(merge.to_search(res, 2401), [res["places"][0]["at"]])
        res["searched"] = res["searched"][:1]
        self.assertEqual(merge.to_search(res), [res["places"][0]["at"]])
        # nobody got out: that is told too
        put(self.d, "surf_%s_%s_v9999_0of1.jsonl" % (L, S), [chunk(0), chunk(1)])
        res, text = merge.ways(self.d, L, S, self.o)
        self.assertEqual(res["places"], [])
        self.assertIn("nobody", "\n".join(text))
        self.assertIsNone(merge.ways(self.d, "zz", S, self.o))

    def test_lines_as_a_person_plans_them_are_told_beside_the_others(self):
        self.lines()
        sure = os.path.join(self.d, "sure")
        os.makedirs(sure)
        self.lines(sure, {"sure": 6, "left": 1.0, "each": 12, "hasty": 9, "unsure": 25, "by_sure": {"grind": [40, 20], "flat": [20, 15]}})
        merge.main(["--work", self.d, "--out", self.o, "--design", "/nonexistent"])
        md = open(os.path.join(self.o, "summary.md")).read()
        self.assertIn("## Lines as a person plans them", md)
        self.assertIn("only moves that also land 6 times out of 6 with their own presses moved by up to 0.1 s, and with every press alone 0.10 s too early and too late, are kept: 70 of 120", md)
        js = json.load(open(os.path.join(self.o, "summary.json")))
        self.assertEqual(js["parts"]["lines as a person plans them"]["different_lines"], 3)
        self.assertEqual(js["parts"]["lines as a person plans them"]["sure"], {"times": 6, "left": 1.0, "each": 12, "hasty": 18, "moves": 120, "kept": 70, "by_how": {"grind": [80, 40], "flat": [40, 30]}})
        self.assertIn("with every press alone 0.10 s too early and too late", open(os.path.join(self.o, "runs", "%s_%s" % (L, S), "sure", "lines.txt")).read())
        self.assertIn("less than 1.0 s left", open(os.path.join(self.o, "runs", "%s_%s" % (L, S), "sure", "lines.txt")).read())
        self.assertNotIn("sure", js["parts"]["lines"])
        self.assertEqual(js["parts"]["jitter of lines as a person plans them"], "not run")
        # the files of the one do not overwrite those of the other
        self.assertTrue(os.path.exists(os.path.join(self.o, "runs", "%s_%s" % (L, S), "sure", "lines.txt")))

    def test_the_whole_thing_runs_with_only_some_of_the_parts(self):
        put(self.d, "surf_%s_%s_v2222_0of1.jsonl" % (L, S), [chunk(0), chunk(1)])
        self.lines()
        merge.main(["--work", self.d, "--out", self.o, "--design", "/nonexistent"])
        md = open(os.path.join(self.o, "summary.md")).read()
        self.assertIn("SURFACES", md)
        self.assertIn("LINES", md)
        self.assertIn("not run", md)            # the parts that are not there are named as not run


if __name__ == "__main__":
    unittest.main()
