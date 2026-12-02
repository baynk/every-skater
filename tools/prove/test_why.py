#!/usr/bin/env python3
"""why.py on made-up rows.   python3 tools/prove/test_why.py"""
import json, os, sys, tempfile, unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import why


def guilty(press, by, room, was=("pop", 10), nxt=("land", 40)):
    return {"i": 1, "press": press, "k": 500, "by": by, "room": room, "was": list(was), "next": list(nxt), "then": "RIDE"}


def cause(plays, what, *g, kind="flip", name="Kickflip"):
    return {"trick": 1, "name": name, "kind": kind, "state": "AIR", "what": what, "tick": 700, "guilty": list(g), "alone": [], "plays": plays, "play": 3, "told": "1|" + what, "pos": [1, 2, 3], "speed": 5.0}


class Why(unittest.TestCase):
    def test_causes_are_put_together_and_the_worst_is_first(self):
        rows = [{"i": 0, "key": "1>2>3", "hands": "sight", "of": [4, 20], "spots": 3, "tricks": 4, "secs": 9.0, "left_out": 1, "causes": [cause(9, "fell: Board still turning", guilty("FLIP down", 10, 4)), cause(6, "the line closed", guilty("POP up", -8, -2), guilty("PUSH up", 3, 1))]},
                {"i": 1, "key": "4>5>6", "hands": "sight", "of": [8, 20], "spots": 3, "tricks": 4, "secs": 9.0, "left_out": 0, "causes": [cause(12, "fell: Board still turning", guilty("FLIP down", 12, 6))]},
                {"i": 2, "key": "7>8>9", "hands": "sight", "of": [20, 20], "spots": 3, "tricks": 4, "secs": 9.0, "causes": []}]
        res = why.together(rows)
        self.assertEqual(res["lines"], 3)
        self.assertEqual(res["not mostly"], 2)
        a, b = res["causes"][:2]
        self.assertEqual((a["press"], a["kind"], a["what"], a["plays"], a["lines"]), ("FLIP down late", "flip", "fell: Board still turning", 21, 2))
        self.assertEqual(a["room_ms"], [33, 50])               # 4 and 6 ticks
        self.assertEqual((b["press"], b["plays"]), ("POP up early + PUSH up late", 6))
        # ... and by which buttons were off, whether early or late: a flick with the jump it belongs to is one cause, the flick alone another
        self.assertEqual([(q["buttons"], q["plays"], q["lines"], q["when"], q["what"]) for q in res["by_buttons"]], [
            ("FLIP down", 21, 2, [("late", 21)], [("fell: Board still turning", 21)]), ("POP up + PUSH up", 6, 1, [("early, late", 6)], [("the line closed", 6)])])
        self.assertEqual(res["plays"], 28)                      # what was not looked at counts as not landed as well
        text = why.tell(res)
        self.assertIn("21 plays in 2 lines", text)
        self.assertIn("21 of 28 plays (75%) in 2 lines  FLIP down", text)
        self.assertIn("4>5>6", text)

    def test_rows_of_one_version_only(self):
        with tempfile.TemporaryDirectory() as d:
            for v, i in (("1111", 0), ("2222", 1)):
                with open(os.path.join(d, "why_aa_bb_sight_v%s_0of1.jsonl" % v), "w") as f:
                    f.write(json.dumps({"i": i, "key": "1", "hands": "sight", "of": [0, 20], "spots": 3, "tricks": 4, "secs": 9.0, "causes": []}) + "\n")
                os.utime(os.path.join(d, "why_aa_bb_sight_v%s_0of1.jsonl" % v), (1000 + i, 1000 + i))
            self.assertEqual([r["i"] for r in why.read(d, "sight")], [1])


if __name__ == "__main__":
    unittest.main()
