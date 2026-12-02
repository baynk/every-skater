"""Tests for coding_sample.py. Run: python3 -m unittest discover -s research"""
import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import coding_sample as cs


def row(i, text="x" * 100, mins=120, up=False):
    return {"id": str(i), "steamid": f"7{i}", "playtime_at_review": mins, "review": text, "t": 1700000000 + i, "voted_up": up}


class Draw(unittest.TestCase):
    def test_same_seed_same_sample_whatever_the_file_order(self):
        rows = [row(i) for i in range(500)]
        a = [r["id"] for r in cs.draw(rows, 40)]
        b = [r["id"] for r in cs.draw(list(reversed(rows)), 40)]
        self.assertEqual(a, b)
        self.assertEqual(len(set(a)), 40)

    def test_filters_short_brief_and_positive(self):
        rows = [row(1, text="short"), row(2, mins=10), row(3, up=True), row(4)]
        self.assertEqual([r["id"] for r in cs.draw(rows, 40)], ["4"])

    def test_small_population_returns_everything(self):
        self.assertEqual(len(cs.draw([row(i) for i in range(7)], 40)), 7)


class DrawGameplay(unittest.TestCase):
    def test_keeps_only_reviews_that_mention_a_moment_to_moment_theme(self):
        rows = [row(1, text="always online drm is a disgrace " * 5), row(2, text="the camera swings and the ragdoll is silly " * 3)]
        self.assertEqual([r["id"] for r in cs.draw_gameplay(rows, 40)], ["2"])

    def test_gameplay_sample_is_stable(self):
        rows = [row(i, text="vert is broken and you bail at random, every single time " * 2) for i in range(90)]
        a = [r["id"] for r in cs.draw_gameplay(rows, 25)]
        self.assertEqual(a, [r["id"] for r in cs.draw_gameplay(list(reversed(rows)), 25)])
        self.assertEqual(len(a), 25)


class TallyBySample(unittest.TestCase):
    def test_samples_are_kept_apart(self):
        rows = [{"sample": "A", "game": "a", "id": "1", "codes": "VERT"}, {"sample": "B", "game": "a", "id": "2", "codes": "BAIL"}]
        self.assertEqual(cs.tally([r for r in rows if r["sample"] == "B"])["a"]["codes"], {"BAIL": 1})


class Tally(unittest.TestCase):
    def test_counts_each_code_once_per_review(self):
        out = cs.tally([{"game": "a", "id": "1", "codes": "BAIL VERT BAIL"}, {"game": "a", "id": "2", "codes": "VERT"}])
        self.assertEqual(out["a"]["n"], 2)
        self.assertEqual(out["a"]["codes"], {"BAIL": 1, "VERT": 2})

    def test_empty_codes_still_count_in_n(self):
        out = cs.tally([{"game": "a", "id": "1", "codes": ""}])
        self.assertEqual(out["a"]["n"], 1)
        self.assertEqual(out["a"]["codes"], {})

    def test_unknown_code_is_an_error(self):
        with self.assertRaises(ValueError):
            cs.tally([{"game": "a", "id": "1", "codes": "NOPE"}])


class Groups(unittest.TestCase):
    def test_union_counts_a_review_once(self):
        rows = [{"sample": "B", "game": "a", "id": "1", "codes": "GRIND_SNAP GRIND_DROP"},
                {"sample": "B", "game": "a", "id": "2", "codes": "VERT"}]
        out = cs.group_counts(rows)
        self.assertEqual(out["grinds"], {"a": 1})
        self.assertEqual(out["ramps and vert"], {"a": 1})

    def test_unique_ids_across_samples(self):
        rows = [{"sample": "A", "game": "a", "id": "1", "codes": "VERT"}, {"sample": "B", "game": "a", "id": "1", "codes": "VERT"}]
        self.assertEqual(cs.unique_reviews(rows, "ramps and vert"), 1)

    def test_every_group_uses_known_codes(self):
        for codes in cs.GROUPS.values():
            self.assertTrue(set(codes) <= set(cs.CODES))


class RampMentions(unittest.TestCase):
    def test_pattern(self):
        for t in ("Spine Transfers flip you", "hip transfer into oblivion", "R2 to level out", "leveling out onto flat",
                  "acid drop into a half pipe", "every quarterpipe sends you", "quarter pipes"):
            self.assertTrue(cs.RAMP.search(t), t)
        for t in ("transferred my save to Steam", "file transfer", "I am coping", "launch day"):
            self.assertFalse(cs.RAMP.search(t), t)

    def test_stance_table(self):
        rows = [{"game": "thps34", "kind": "pos", "steamid": "1", "stance": "complaint"},
                {"game": "thps34", "kind": "pos", "steamid": "2", "stance": "praise"},
                {"game": "thps34", "kind": "neg", "steamid": "3", "stance": "complaint"}]
        out = cs.stances(rows)
        self.assertEqual(out["thps34"]["pos"], {"complaint": 1, "praise": 1})
        self.assertEqual(out["thps34"]["neg"], {"complaint": 1})

    def test_bail_pattern(self):
        for t in ("no blood when you bail", "weird glitchy VHS rewind thing", "wiping out kind of sucks", "animate you getting up when you bail",
                  "out of place glitch effect", "warping you back on your feet", "gorey themed wipeouts"):
            self.assertTrue(cs.BAILS.search(t), t)
        for t in ("bloody good game", "glitchy servers", "jailbait"):
            self.assertFalse(cs.BAILS.search(t), t)

    def test_bail_stances_allowed(self):
        out = cs.stances([{"game": "thps34", "kind": "pos", "steamid": "1", "stance": "soft"}], cs.BAIL_STANCES)
        self.assertEqual(out["thps34"]["pos"], {"soft": 1})

    def test_stance_values(self):
        with self.assertRaises(ValueError):
            cs.stances([{"game": "g", "kind": "pos", "steamid": "1", "stance": "bad"}])


class Rank(unittest.TestCase):
    ROWS = ([{"sample": "B", "game": "thps34", "id": str(i), "codes": "VERT", "url": ""} for i in range(2)]
            + [{"sample": "B", "game": "thps34", "id": str(i), "codes": "CAM", "url": ""} for i in range(2, 4)]
            + [{"sample": "B", "game": "skate", "id": str(i), "codes": "CAM", "url": ""} for i in range(4)])

    def test_score_is_mean_of_thps_share_and_all_share_times_hurt(self):
        r = {x["name"]: x for x in cs.rank(self.ROWS, [("ramps", ["VERT"], 5), ("camera", ["CAM"], 4)])}
        self.assertAlmostEqual(r["ramps"]["thps"], 0.5)
        self.assertAlmostEqual(r["ramps"]["all"], 0.25)
        self.assertAlmostEqual(r["ramps"]["score"], 100 * 0.375 * 5)
        self.assertAlmostEqual(r["camera"]["score"], 100 * 0.625 * 4)

    def test_sorted_by_score(self):
        self.assertEqual([x["name"] for x in cs.rank(self.ROWS, [("ramps", ["VERT"], 5), ("camera", ["CAM"], 4)])], ["camera", "ramps"])

    def test_rank_table_codes_exist_and_do_not_repeat(self):
        seen = []
        for _, codes, hurt in cs.RANK:
            self.assertTrue(set(codes) <= set(cs.CODES))
            self.assertIn(hurt, (1, 2, 3, 4, 5))
            seen += codes
        self.assertEqual(len(seen), len(set(seen)))


class Union(unittest.TestCase):
    def test_complainers_counts_each_reviewer_once(self):
        coded = [{"game": "thps34", "codes": "VERT", "url": "https://steamcommunity.com/profiles/111/recommended/2545710/"},
                 {"game": "skate", "codes": "VERT FLOAT", "url": "https://steamcommunity.com/profiles/222/recommended/3354750/"},
                 {"game": "skate", "codes": "CAM", "url": "https://steamcommunity.com/profiles/333/recommended/3354750/"}]
        mentions = [{"game": "thps34", "kind": "neg", "steamid": "111", "stance": "complaint"},
                    {"game": "thps34", "kind": "pos", "steamid": "444", "stance": "complaint"},
                    {"game": "thps34", "kind": "pos", "steamid": "555", "stance": "praise"}]
        self.assertEqual(cs.complainers(coded, ["VERT"], mentions, {"complaint"}), 3)


class Wilson(unittest.TestCase):
    def test_known_value(self):
        lo, hi = cs.wilson(5, 40)
        self.assertAlmostEqual(lo, 0.0546, places=3)
        self.assertAlmostEqual(hi, 0.2611, places=3)

    def test_zero(self):
        lo, hi = cs.wilson(0, 40)
        self.assertEqual(lo, 0.0)
        self.assertLess(hi, 0.1)


if __name__ == "__main__":
    unittest.main()
