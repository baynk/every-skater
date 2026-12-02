#!/usr/bin/env python3
import os, subprocess, sys, tempfile, unittest

HERE = os.path.dirname(os.path.abspath(__file__))


def run(d, *a):
    r = subprocess.run([sys.executable, os.path.join(HERE, "p_tests.py"), *[os.path.join(d, x) for x in a]], capture_output=True, text=True)
    return r.returncode, r.stdout


class PTests(unittest.TestCase):
    def setUp(self):
        self.t = tempfile.TemporaryDirectory()
        self.d = self.t.name
        for f in ("one", "two"):
            os.mkdir(os.path.join(self.d, f))

    def put(self, name, text):
        with open(os.path.join(self.d, name), "w") as f:
            f.write(text)

    def test_the_red_one_is_told_and_the_code_says_so(self):
        self.put("one/a.txt", "PASS p1_x.gd:test_a (3 ms)  {}\nFAIL p1_x.gd:test_b (3 ms)  {}\n     - too long: 5\n     - and wide: 6\n2 tests, 1 failed, 0.1 s\n")
        code, out = run(self.d, "one")
        self.assertEqual(code, 1)
        self.assertIn("2 tests, 1 passed, 1 red", out)
        self.assertIn("too long: 5", out)
        self.assertNotIn("and wide", out)

    def test_run_again_it_is_green_and_what_it_was_stays_told(self):
        self.put("one/a.txt", "FAIL p1_x.gd:test_b (3 ms)  {}\n     - too long: 5\n")
        self.put("two/a.txt", "PASS p1_x.gd:test_b (3 ms)  {}\n")
        code, out = run(self.d, "one", "two")
        self.assertEqual(code, 0)
        self.assertIn("1 tests, 1 passed, 0 red", out)
        self.assertIn("red in one: too long: 5", out)

    def test_a_later_red_counts(self):
        self.put("one/a.txt", "PASS p1_x.gd:test_b (3 ms)  {}\n")
        self.put("two/a.txt", "FAIL p1_x.gd:test_b (3 ms)  {}\n     - short\n")
        self.assertEqual(run(self.d, "one", "two")[0], 1)

    def test_a_file_that_does_not_compile_is_red(self):
        self.put("one/a.txt", "FAIL x_dbg.gd does not compile\n1 tests, 1 failed, 1.0 s\n")
        code, out = run(self.d, "one")
        self.assertEqual(code, 1)
        self.assertIn("1 red", out)


if __name__ == "__main__":
    unittest.main()
