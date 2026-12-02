#!/usr/bin/env python3
"""Does everything that EVIDENCE.md names exist for somebody who has only a clean clone of this repository?

  .venv/bin/python -I tools/deliver/test_evidence.py [rounds/03/EVIDENCE.md ...]      (without a name: the newest round that has one)

A path that git does not know does not count, however it lies on this disk: work/ is scratch, rounds/*/build and rounds/*/film are too big for git. For those two the paper has to name a
checksum that is in git (rounds/N/zip.sha256, rounds/N/film/README.txt). Also the files that a file of evidence names in its own lines are looked up one step deep (verdicts, reports, counts).
From round 4 on also the table of the six conditions: each is there in PROMPT.md's own words, with a state (met, partly met, not met, not shown yet), a command whose program is in git and, when it is shown, files that are
in git; the paper names the app (commit, checksum) that rounds/N/what.txt and zip.sha256 name; and deliver/facts.json, when its zip is of that round, says the same states. What stands in a row that is not shown yet, and
in lines of commands, may still be to come: it is told, and is no fault.
Ends with 1 and the list when something is missing.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATH = re.compile(r"(?<![\w/])((?:rounds|tools|game|research|work|deliver|design|refs)/[\w./*{}|+-]+)")


STATE = re.compile(r"^\**(met|partly met|not met|not shown yet)\b")
GOAL = Path(__file__).resolve().parents[2] / "PROMPT.md"


def asked():
    """The six conditions, as they were asked for."""
    part = GOAL.read_text(encoding="utf-8").split("\n## The goal\n")[1].split("\n## ")[0]
    return [m.group(1).strip() for m in re.finditer(r"(?m)^\d\. (.+)$", part)]


def table(text):
    """[(condition, state, command, where)]"""
    out = []
    for l in text.splitlines():
        c = [x.strip() for x in l.strip().strip("|").split("|")]
        if l.startswith("| ") and len(c) == 4 and re.match(r"[\da-z]\. ", c[0]):
            out.append(c)
    return out


def strict(paper):
    m = re.match(r"rounds/(\d+)[a-z]*/", paper)
    return bool(m) and int(m.group(1)) >= 4


def programs(text):
    """Every program of tools/ that is called."""
    return [p for p in named(text) if p.startswith("tools/") and re.search(r"\.(py|sh|gd|swift)$", p)]


def prose(text):
    """A paper without its table and without its lines of commands."""
    text = re.sub(r"(?ms)^```.*?^```[^\n]*$", "", text)
    return "\n".join(l for l in text.splitlines() if not l.startswith(("    ", "\t")) and not re.match(r"\| [\da-z]\. ", l))


def commands(text):
    fenced = re.findall(r"(?ms)^```[^\n]*\n(.*?)^```", text)
    return "\n".join(fenced + [l for l in re.sub(r"(?ms)^```.*?^```[^\n]*$", "", text).splitlines() if l.startswith(("    ", "\t"))])


def gone(p, tracked, dirs):
    """Why a clean clone has not got this, or nothing."""
    if p.startswith("work/"):
        return "lies in work/, which git leaves out (merge its branch, or copy it into rounds/)"
    if re.match(r"rounds/\d+[a-z]*/build(/|$)", p):
        n = p.split("/")[1]
        return "" if "rounds/%s/zip.sha256" % n in tracked else "too big for git, and no checksum of it is (rounds/%s/zip.sha256)" % n
    if re.match(r"rounds/\d+[a-z]*/film/.*\.mp4$", p):
        return "" if "rounds/%s/film/README.txt" % p.split("/")[1] in tracked else "too big for git, and no README beside it says its checksum"
    if p in tracked or p in dirs:
        return ""
    return "is on this disk and not in git" if (ROOT / p).exists() else "is not there at all"


def folders(tracked):
    return {"/".join(f.split("/")[:i]) for f in tracked for i in range(1, f.count("/") + 1)}


def conditions(paper, text, tracked):
    """(faults, [(path, why)] of what is still to come)."""
    bad, come, dirs = [], [], folders(tracked)
    rows, asks, n = {c[0].split(".")[0]: c for c in table(text)}, asked(), paper.split("/")[1]
    shown = False
    for i, a in enumerate(asks, 1):
        if str(i) not in rows:
            bad.append("condition %d. is not in the table" % i)
        elif rows[str(i)][0].split(". ", 1)[1] != a:
            bad.append("condition %d. is not asked word for word as in PROMPT.md" % i)
    for k, (ask, state, cmd, where) in rows.items():
        m = STATE.match(state)
        if not m:
            bad.append("%s. has no state: %s" % (k, state[:60]))
        is_shown = bool(m) and m.group(1) != "not shown yet"
        shown |= is_shown
        if not re.search(r"`[^`]+`", cmd):
            bad.append("%s. has no command" % k)
        if is_shown and not named(where):
            bad.append("%s. is said to be %s and names no file" % (k, m.group(1)))
        for p in programs(cmd) + named(where) + [p for p in named(state) if not p.startswith("tools/")]:
            why = gone(p, tracked, dirs)
            if why:
                (bad.append("%s.: %s %s" % (k, p, why)) if is_shown else come.append((p, why)))
    if not table(text):
        return bad, come
    sha, what = "rounds/%s/zip.sha256" % n, "rounds/%s/what.txt" % n
    if sha in tracked and what in tracked:
        s = re.search(r"\bsha256 ([0-9a-f]{4,})", text)
        if not s or not (ROOT / sha).read_text().startswith(s.group(1)):
            bad.append("the checksum in the paper is not the one of %s (zip.sha256)" % sha)
        c = re.search(r"\b[Cc]ommit ([0-9a-f]{4,})", text)
        if not c or "commit " + c.group(1) not in (ROOT / what).read_text():
            bad.append("the commit in the paper is not the one of %s (what.txt)" % what)
    elif shown:
        bad.append("something is shown, and nothing says of which app (%s, %s)" % (sha, what))
    facts = ROOT / "deliver/facts.json"
    if facts.exists():
        f = json.loads(facts.read_text(encoding="utf-8"))
        if str(f.get("game", {}).get("zip", "")).startswith("rounds/%s/" % n):
            for i, g in enumerate(f.get("goal", []), 1):
                a, b = STATE.match(g["state"]), STATE.match(rows[str(i)][1]) if str(i) in rows else None
                if not a or not b or a.group(1) != b.group(1):
                    bad.append("condition %d. is %s in the paper and %s in deliver/facts.json" % (i, rows[str(i)][1][:20] if str(i) in rows else "?", g["state"][:20]))
    return bad, come


def in_git():
    return set(subprocess.run(["git", "-C", str(ROOT), "ls-files"], capture_output=True, text=True).stdout.splitlines())


def named(text):
    out = []
    for m in PATH.finditer(text):
        p = m.group(1).rstrip(".,;:)`'\"|").rstrip("/")
        if "/" in p and not any(x in p for x in "*{}|"):
            out.append(p)
    return list(dict.fromkeys(out))


def missing(paper, tracked):
    """[(path, why)] of what a clean clone has not got."""
    text = (ROOT / paper).read_text(encoding="utf-8")
    out, dirs = [], folders(tracked)
    paths = named(text) if not strict(paper) else list(dict.fromkeys(named(prose(text)) + programs(commands(text))))
    for p in paths:
        # a command's outputs ("OUT") and the folders of a branch that is not merged are told as they are
        why = gone(p, tracked, dirs)
        if why:
            out.append((p, why))
    return out


def self_test():
    """The reading of a paper, with planted ones (run with --self)."""
    assert named("`rounds/03/film/run.mp4`, tools/x.py; see rounds/02/a/b.md.") == ["rounds/03/film/run.mp4", "tools/x.py", "rounds/02/a/b.md"]
    assert named("tests/*.gd {a|b} rounds/*/build work/...") == []
    import tempfile
    global ROOT
    old = ROOT
    with tempfile.TemporaryDirectory() as d:
        ROOT = Path(d)
        (ROOT / "E.md").write_text("rounds/09/a.md rounds/09/gone.md work/x/y.txt rounds/09/build/T.zip rounds/09/dir rounds/08/build/T.zip")
        (ROOT / "rounds/09").mkdir(parents=True)
        (ROOT / "rounds/09/a.md").write_text("x")
        m = dict(missing("E.md", {"rounds/09/a.md", "rounds/09/dir/z.txt", "rounds/08/zip.sha256", "rounds/09/zip.sha256"}))
        assert m.keys() == {"rounds/09/gone.md", "work/x/y.txt"}, m
        ROOT = old
        assert "clean" in m["work/x/y.txt"] or "work" in m["work/x/y.txt"]
    # a round may have a letter (rounds/07d)
    assert strict("rounds/07d/EVIDENCE.md") and strict("rounds/04/EVIDENCE.md") and not strict("rounds/03/EVIDENCE.md")
    assert gone("rounds/07d/build/T.zip", {"rounds/07d/zip.sha256"}, set()) == ""
    assert gone("rounds/07d/build/T.zip", set(), set()).startswith("too big for git")
    self_test_conditions()
    print("ok: the reading of a paper")


def self_test_conditions():
    """The six conditions of a paper of round 4 and later, with planted ones."""
    global ROOT
    import tempfile
    old = ROOT
    asks = asked()
    assert len(asks) == 6 and asks[0] == "The game launches and runs start to finish with no errors." and asks[5].startswith("A critic new to the game preferred yours"), asks
    head = "# Evidence\n\nCommit abcdef12, sha256 0123456789ab.\n\n| Condition | State | Command | Where |\n|---|---|---|---|\n"
    row = lambda i, state="not shown yet", cmd="`python3 tools/x.py OUT`", where="rounds/09/a.json": "| %d. %s | %s | %s | %s |\n" % (i + 1, asks[i], state, cmd, where)
    with tempfile.TemporaryDirectory() as d:
        ROOT = Path(d)
        (ROOT / "deliver").mkdir()
        facts = lambda zip_, *states: (ROOT / "deliver/facts.json").write_text(json.dumps({"game": {"zip": zip_}, "goal": [{"state": s} for s in states]}))
        facts("rounds/08/build/T.zip", *["met"] * 6)
        (ROOT / "rounds/09").mkdir(parents=True)
        (ROOT / "rounds/09/zip.sha256").write_text("0123456789abcdef  rounds/09/build/T.zip\n")
        (ROOT / "rounds/09/what.txt").write_text("commit abcdef1234567890\n")
        git = {"tools/x.py", "rounds/09/a.json", "rounds/09/zip.sha256", "rounds/09/what.txt"}
        empty = head + "".join(row(i) for i in range(6))
        say = lambda text, tracked=git: conditions("rounds/09/EVIDENCE.md", text, tracked)
        assert say(empty) == ([], []), say(empty)
        # what is to come is told and is no fault; what is shown has to be there
        bad, come = say(empty, {"tools/x.py"})
        assert bad == [] and [c[0] for c in come] == ["rounds/09/a.json"] * 6, (bad, come)
        bad, _ = say(empty.replace(row(1), row(1, "**met**")), git - {"rounds/09/a.json"})
        assert len(bad) == 1 and "rounds/09/a.json" in bad[0], bad
        bad, _ = say(empty.replace(row(1), row(1, "met", where="see there")))
        assert len(bad) == 1 and "names no file" in bad[0], bad
        bad, _ = say(empty.replace(row(1), row(1, "met", cmd="by eye")))
        assert len(bad) == 1 and "no command" in bad[0], bad
        bad, _ = say(empty.replace(row(1), row(1, "met", cmd="`tools/gone.py`")))
        assert len(bad) == 1 and "tools/gone.py" in bad[0], bad
        # a command may have work/ and outputs in it: they are no evidence
        assert say(empty.replace(row(1), row(1, "met", cmd="`tools/x.py work/snap/final rounds/09/new`"))) == ([], [])
        bad, _ = say(empty.replace(row(1), row(1, "nearly")))
        assert len(bad) == 1 and "state" in bad[0], bad
        bad, _ = say(empty.replace(row(3), ""))
        assert len(bad) == 1 and "4." in bad[0], bad
        bad, _ = say(empty.replace(asks[4], "Ten runs, and nothing broke."))
        assert len(bad) == 1 and "5." in bad[0] and "word for word" in bad[0], bad
        # of which app
        bad, _ = say(empty.replace("0123456789ab", "ffff"))
        assert len(bad) == 1 and "zip.sha256" in bad[0], bad
        bad, _ = say(empty.replace("abcdef12", "ffff"))
        assert len(bad) == 1 and "what.txt" in bad[0], bad
        bad, _ = say(empty.replace(row(0), row(0, "met")), git - {"rounds/09/zip.sha256", "rounds/09/what.txt"})
        assert len(bad) == 1 and "which app" in bad[0], bad
        # what the page says is what the paper says
        facts("rounds/09/build/T.zip", "met", *["not shown yet"] * 5)
        bad, _ = say(empty)
        assert len(bad) == 1 and "1." in bad[0] and "facts.json" in bad[0], bad
        # what else was asked stands in rows with a letter: the same rules, in our words
        facts("rounds/08/build/T.zip", *["met"] * 6)
        more = lambda state: "| a. Two frames | %s | `python3 tools/x.py` | rounds/09/b.txt |\n" % state
        bad, come = say(empty + more("not shown yet"))
        assert bad == [] and [c[0] for c in come] == ["rounds/09/b.txt"], (bad, come)
        bad, _ = say(empty + more("met"))
        assert len(bad) == 1 and bad[0].startswith("a.: rounds/09/b.txt"), bad
        bad, _ = say(empty + more("yes"))
        assert len(bad) == 1 and "state" in bad[0], bad
        # outside of the table: lines of commands may name what is to come, sentences may not
        (ROOT / "rounds/09/EVIDENCE.md").write_text(empty + "\n    zsh tools/x.py rounds/09/later\n\n```\ntools/x.py rounds/09/later2\n```\nSee rounds/09/never.txt.\n")
        facts("rounds/08/build/T.zip", *["met"] * 6)
        m = dict(missing("rounds/09/EVIDENCE.md", git))
        assert m.keys() == {"rounds/09/never.txt"}, m
        (ROOT / "rounds/09/EVIDENCE.md").write_text(empty + "\n```\npython3 tools/gone.py\n```\n")
        m = dict(missing("rounds/09/EVIDENCE.md", git))
        assert m.keys() == {"tools/gone.py"}, m
        ROOT = old


def main():
    if "--self" in sys.argv:
        return self_test()
    papers = [a for a in sys.argv[1:] if not a.startswith("-")]
    if not papers:
        papers = [max((p for p in (ROOT / "rounds").glob("*/EVIDENCE.md")), key=lambda p: p.parent.name).relative_to(ROOT).as_posix()]
    tracked, bad = in_git(), 0
    for paper in papers:
        m = missing(paper, tracked)
        print("%s: %d paths named, %d missing in a clean clone" % (paper, len(named((ROOT / paper).read_text(encoding="utf-8"))), len(m)))
        for p, why in m:
            print("   %s: %s" % (p, why))
        bad += len(m)
        if strict(paper):
            faults, come = conditions(paper, (ROOT / paper).read_text(encoding="utf-8"), tracked)
            for x in faults:
                print("   " + x)
            print("   the six conditions: %d faults; %d things named that are still to come" % (len(faults), len(come)))
            for p, why in come:
                print("      to come: %s" % p)
            bad += len(faults)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
