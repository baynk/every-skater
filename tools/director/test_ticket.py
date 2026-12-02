#!/usr/bin/env python3
"""Tests of ticket.py: python3 tools/director/test_ticket.py"""
import os
import sys
import tempfile
import time
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ticket as t


class Ticket(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()

    def names(self, *p):
        q = os.path.join(self.d, *p)
        return sorted(f[:-5] for f in os.listdir(q) if f.endswith(".json")) if os.path.isdir(q) else []

    def test_in_order_as_many_as_fit(self):
        t.add(self.d, "1_a", 1, "true")
        t.add(self.d, "2_long", 100, "true")
        t.add(self.d, "3_b", 1, "true")
        t.work(self.d, 20)
        self.assertEqual((self.names("done"), self.names()), (["1_a", "3_b"], ["2_long"]))

    def test_put_aside_stays_and_is_not_begun_twice_in_one_ticket(self):
        t.add(self.d, "1_a", 1, "sh -c 'echo x >> %s/n; exit 3'" % self.d)
        t.work(self.d, 20)
        self.assertEqual((self.names(), open(self.d + "/n").read()), (["1_a"], "x\n"))

    def test_what_fails_is_out_of_the_way(self):
        t.add(self.d, "1_a", 1, "false")
        t.add(self.d, "2_b", 1, "true")
        t.work(self.d, 20)
        self.assertEqual((self.names("failed"), self.names("done")), (["1_a"], ["2_b"]))

    def test_it_is_told_what_is_left(self):
        t.add(self.d, "1_a", 1, "sh -c 'echo {left} > %s/n'" % self.d)
        t.work(self.d, 50)
        self.assertIn(int(open(self.d + "/n").read()), (35, 36))

    def test_nothing_goes_on_after_the_ticket(self):
        t.add(self.d, "1_a", 1, "sleep 60")
        a = time.time()
        t.work(self.d, 4)
        self.assertLess(time.time() - a, 7)


if __name__ == "__main__":
    unittest.main()
