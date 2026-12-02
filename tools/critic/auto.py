"""The play commands of somebody who writes no files of his own: the program names the pictures and keeps the keys (rounds/05/player/play, rounds/05/critic/play).

    auto.py SHOTS_DIR do "step 300; look; hold w; step 60; release w; strip 60 10 3 420"
        prints the command for tools/critic/play.sh, one argument a line; what is said to the player goes to the third file descriptor of nobody: the names of the pictures, after "#"
    auto.py --self

`look [width]` is a picture of the screen (1280 wide unless said), `strip N EVERY COLS WIDTH` is N frames stepped with a picture every EVERY, COLS in a row, each WIDTH wide. The pictures are called 001.jpg, 002.jpg ...
"""
import os
import re
import sys


def begin(d):
    n = [int(m.group(1)) for f in (os.listdir(d) if os.path.isdir(d) else []) for m in [re.match(r"(\d{3,})\.jpg$", f)] if m]
    return max(n, default=0)


class Names:
    def __init__(self, d):
        self.d, self.n, self.made = d, begin(d), []

    def next(self):
        self.n += 1
        p = os.path.join(self.d, "%03d.jpg" % self.n)
        self.made.append(p)
        return p


def part(words, names):
    if not words:
        return None
    if words[0] == "look":
        return "shot %s %s" % (names.next(), words[1] if len(words) > 1 else "1280")
    if words[0] == "strip" and len(words) == 5 and all(w.isdigit() for w in words[1:]):
        return "strip %s %s" % (names.next(), " ".join(words[1:]))
    if words[0] in ("hold", "release", "tap", "step"):
        return " ".join(words)
    raise SystemExit("not a command: %s" % " ".join(words))


def command(d, args):
    names = Names(d)
    if args and args[0] == "do":
        parts = [part(p.split(), names) for p in " ".join(args[1:]).split(";")]
        return ["do", "; ".join(p for p in parts if p)], names.made
    if args and args[0] in ("look", "strip"):
        return ["do", part(args, names)], names.made
    if args and args[0] == "step":
        return ["do", part(args, names)], names.made
    if args and args[0] in ("launch", "quit"):
        return [args[0]], []
    raise SystemExit("only: launch, do, look, strip, step, quit (HOW_TO.md)")


def self_test():
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        assert command(d, ["do", "step 300; look"]) == (["do", "step 300; shot %s/001.jpg 1280" % d], [d + "/001.jpg"])
        open(d + "/001.jpg", "w").close()
        open(d + "/014.jpg", "w").close()
        assert command(d, ["do", "hold w; step 9; release w; strip 60 10 3 420; look 640"])[0][1] == "hold w; step 9; release w; strip %s/015.jpg 60 10 3 420; shot %s/016.jpg 640" % (d, d)
        assert command(d, ["strip", "60", "6", "4", "480"]) == (["do", "strip %s/015.jpg 60 6 4 480" % d], [d + "/015.jpg"])
        assert command(d, ["launch"]) == (["launch"], [])
        for bad in (["do", "shot /etc/x 1"], ["save", "/x"], ["do", "strip /x 1 2 3 4"], ["call", "x"], []):
            try:
                command(d, bad)
            except SystemExit:
                continue
            raise AssertionError(bad)
    print("auto: 9 tests, 0 red")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self"]:
        self_test()
    else:
        c, made = command(sys.argv[1], sys.argv[2:])
        print("\n".join(c))
        for m in made:
            print("#" + m)
