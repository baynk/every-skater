#!/usr/bin/env python3
"""The wrapper a critic plays with keeps everything of a round in that round's folder, takes the app it is given (a blank in its path), and never writes into an earlier round.

  .venv/bin/python -I tools/critic/test_play.py [-v]

Nothing is begun: play.sh and hold.sh are copied into a folder with small programs in the place of tools/play.py and tools/heavy.py, which write down how they were called.
"""
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
PORT = "7869"


class PlayTest(unittest.TestCase):
    def setUp(self):
        self.d = os.path.realpath(tempfile.mkdtemp(prefix="critic of it "))
        for p in ("tools/critic", ".venv/bin", "rounds/03/critic", "rounds/04/critic", "rounds/04/build/Every Skater.app"):
            os.makedirs(os.path.join(self.d, p))
        for f in ("play.sh", "hold.sh", "lines.py"):
            shutil.copy(os.path.join(ROOT, "tools/critic", f), os.path.join(self.d, "tools/critic", f))
        self.write(".venv/bin/python", '#!/bin/sh\nprintf "%s\\n" "$@" | /usr/bin/python3 -c "import json,sys; print(json.dumps(sys.stdin.read().splitlines()))" >> "' + self.d + '/called"\necho \'{"frame": 60}\'\n', True)
        self.write("tools/heavy.py", "import sys\n")
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("CRITIC", "PLAY"))}
        self.env["CRITIC_PORT"] = PORT

    def tearDown(self):
        shutil.rmtree(self.d)

    def write(self, p, t, x=False):
        with open(os.path.join(self.d, p), "w") as f:
            f.write(t)
        if x:
            os.chmod(os.path.join(self.d, p), 0o755)

    def called(self):
        p = os.path.join(self.d, "called")
        return [json.loads(l) for l in open(p)] if os.path.exists(p) else []

    def play(self, *a, **env):
        e = dict(self.env, **env)
        d = e.get("CRITIC_DIR", os.path.join(self.d, "work", "critic03"))
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, "held"), "w") as f:      # (a turn is held: nothing has to be waited for)
            f.write("1\n")
        return subprocess.run(["zsh", os.path.join(self.d, "tools/critic/play.sh"), *a], env=e, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)

    def rounds(self):
        return sorted(os.path.relpath(os.path.join(d, x), self.d) for d, ds, fs in os.walk(os.path.join(self.d, "rounds")) for x in ds + fs if ".app" not in d)

    def test_a_round_keeps_what_is_its_own(self):
        r4 = os.path.join(self.d, "rounds/04/critic")
        r = self.play("save", os.path.join(r4, "keys.json"), CRITIC_HOME=r4, CRITIC_DIR=os.path.join(self.d, "work/critic04"), CRITIC_APP=os.path.join(self.d, "rounds/04/build/Every Skater.app"))
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertEqual([x for x in self.rounds() if x.startswith("rounds/03")], ["rounds/03", "rounds/03/critic"], "nothing new in an earlier round")
        self.assertTrue(os.path.isdir(os.path.join(r4, "shots")) and os.path.isdir(os.path.join(r4, "tapes")))
        self.assertEqual(self.called()[0], ["tools/play.py", "save", os.path.join(r4, "keys.json")])

    def test_the_game_is_given_that_rounds_tapes_and_that_app(self):
        r4, app, d = os.path.join(self.d, "rounds/04/critic"), os.path.join(self.d, "rounds/04/build/Every Skater.app"), os.path.join(self.d, "work/critic04")
        os.makedirs(d)
        subprocess.run(["zsh", os.path.join(self.d, "tools/critic/hold.sh")], env=dict(self.env, CRITIC_HOME=r4, CRITIC_APP=app, CRITIC_DIR=d, PLAY_PORT=PORT), stdin=subprocess.DEVNULL, capture_output=True, timeout=60)
        c = self.called()[0]
        self.assertEqual(c[:4], ["tools/play.py", "launch", "--app", app], "in one piece")
        self.assertIn("--tapes=" + os.path.join(r4, "tapes"), c)
        self.assertIn("--log=" + os.path.join(d, "log.json"), c)

    def test_without_a_word_it_is_the_critic_of_round_3(self):
        os.makedirs(os.path.join(self.d, "rounds/03/build/Tailrace.app"))
        r = self.play("save", "/x/keys.json")
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertTrue(os.path.isdir(os.path.join(self.d, "rounds/03/critic/tapes")))

    def test_round_4s_own_wrappers(self):
        """rounds/04/critic/play and rounds/04/player/play: everything of round 4, each in a folder of its own (in round 3 the second agent's runs were written over the first one's); what they are told names no
        other round and no other app."""
        seen = []
        for who, paper in (("critic", "CRITIC.md"), ("player", "PLAYER.md")):
            p = os.path.join(ROOT, "rounds/04", who)
            t = open(os.path.join(p, "play")).read()
            for w in ("CRITIC_HOME", "CRITIC_APP", "Every Skater.app", "rounds/04/"):
                self.assertIn(w, t)
            seen.append((re.search(r"work/(\w+)", t).group(1), re.search(r"CRITIC_PORT:-(\d+)", t).group(1)))
            self.assertTrue(os.access(os.path.join(p, "play"), os.X_OK))
            for f in ("HOW_TO.md", paper, "play"):
                t = open(os.path.join(p, f)).read()
                self.assertNotIn("rounds/03", t, f)
                self.assertNotIn("Tailrace", t, f)
            for f in ("HOW_TO.md", paper):
                self.assertIn("rounds/04/" + who, open(os.path.join(p, f)).read())
        self.assertNotEqual(seen[0][0], seen[1][0])
        self.assertNotEqual(seen[0][1], seen[1][1])

    def test_the_wrappers_of_round_4_are_begun(self):
        for who in ("critic", "player"):
            h = os.path.join(self.d, "rounds/04", who)
            os.makedirs(h, exist_ok=True)
            shutil.copy(os.path.join(ROOT, "rounds/04", who, "play"), os.path.join(h, "play"))
            d = os.path.join(self.d, "work/critic04_" + who)
            os.makedirs(d)
            with open(os.path.join(d, "held"), "w") as f:
                f.write("1\n")
            r = subprocess.run([os.path.join(h, "play"), "save", os.path.join(h, "keys.json")], env=self.env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertIn(["tools/play.py", "save", os.path.join(h, "keys.json")], self.called())
            self.assertTrue(os.path.isdir(os.path.join(h, "tapes")))
        self.assertEqual([x for x in self.rounds() if x.startswith("rounds/03")], ["rounds/03", "rounds/03/critic"])

if __name__ == "__main__":
    unittest.main()
