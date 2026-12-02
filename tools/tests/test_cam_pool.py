import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "check"))
import cam_pool as cp

A = """x
                          main       now
covered                    3         1
BETWEEN > 10              10         4
APPROACH seen %         50.0      80.0
  pictures               100       100
  behind him %          40.0      10.0
VERT under 30 %         20.0       0.0
  head and lip %        90.0     100.0
  vert pictures           50        50
"""
B = A.replace("50.0      80.0", "90.0      90.0").replace("100       100", "300       300")


class Pool(unittest.TestCase):
    def test_shares_are_weighed_by_their_pictures_and_counts_are_added(self):
        with tempfile.TemporaryDirectory() as d:
            for n, t in (("a", A), ("b", B)):
                with open(os.path.join(d, n), "w") as f:
                    f.write(t)
            cams, rows = cp.pool([os.path.join(d, "a"), os.path.join(d, "b")])
        self.assertEqual(cams, ["main", "now"])
        self.assertEqual(rows["APPROACH seen %"], [80.0, 87.5])
        self.assertEqual(rows["APPROACH behind him %"], [40.0, 10.0])
        self.assertEqual(rows["BETWEEN > 10"], [20, 8])
        self.assertEqual(rows["VERT under 30 %"], [20.0, 0.0])
        self.assertEqual(rows["covered"], [6, 2])


if __name__ == "__main__":
    unittest.main()
