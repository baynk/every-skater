#!/usr/bin/env python3
"""At most eight heavy jobs of this run at one time on the MacBook, over all agents and workflows; none is started while memory is tight (Ryan, Nov 27: three; Nov 29: "5 jobs"; Nov 30: "yes" to eight).

  tools/heavy.py run [--short] [--first: main's staging only] [--slots K] [--least M] [--what "words"] [--wait SECONDS] -- CMD ...
        waits for K slots (default 1; with --least M it takes what is free, M to K of them), runs CMD, gives them back; ends with CMD's code.
        CMD finds in HEAVY_SLOTS how many it has (a program that starts that many processes: JOBS=$HEAVY_SLOTS).
  tools/heavy.py who        who has slots, who waits, how tight memory is

Heavy: every Godot that searches, proves, tests, films or draws; a bake; Blender; a model; a build; a test run of more than some seconds.
One of the eight slots is kept for short jobs (--short: at most 150 s, then it is ended with 124; one test file, one strip, one audit): use it for everything that is short.
One is kept for long ones while one waits; the rest go to whoever has waited longer. A long job that asks for all of them waits for all of them. First come, first served (short and long each). A slot is a file in work/heavy with the process that has it; one whose process is gone is free. Inside a job nothing waits
(HEAVY_HELD). Tight: macOS's own pressure level above normal, less than 20 % of memory free, or more than 20 MB a second being swapped out. --wait (default 7200) over: ends with 75, nothing was started.
A file work/heavy/closed closes the gate (tools/check/watch_mac.py writes it when the system begins to hang); its words are the reason; main removes it.
In a git worktree `work` is a link to the project's, so all count together.
"""
import fcntl
import json
import os
import signal
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from procs import alive, family, holds

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.environ.get("HEAVY_DIR", os.path.join(ROOT, "work", "heavy"))
N = int(os.environ.get("HEAVY_N", "8"))
EVERY = float(os.environ.get("HEAVY_EVERY", "1.0"))
SHORT = float(os.environ.get("HEAVY_SHORT", "150"))
FREE, OUT = 20.0, 20.0


def said(*cmd, secs=4.0):
    """What a program says; nothing if it does not come back (Nov 27 12:30: `ps` of all processes hung in the kernel, and everybody who had asked hung with it)."""
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=secs).stdout
    except (subprocess.TimeoutExpired, OSError):
        return ""


def read(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (FileNotFoundError, ValueError):
        return None


def out_per_second():
    """Megabytes a second that are being swapped out (since somebody looked last, at least four seconds ago)."""
    path = os.path.join(DIR, "swapouts.json")
    w = [l.split(":")[1].strip().rstrip(".") for l in said("vm_stat").splitlines() if l.startswith("Swapouts")]
    now, n, old = time.time(), int(w[0]) if w else 0, read(path)
    if old is None or now - old["at"] >= 4.0:
        put(path, {"at": now, "n": n, "rate": 0.0 if old is None else max(0, n - old["n"]) * 16384 / 1e6 / (now - old["at"])})
    return read(path)["rate"] if old is not None else 0.0


def tight():
    """Why memory is tight, or nothing: macOS says so (its pressure level), too little of it is free, or pages are being swapped out right now."""
    e = os.environ.get
    try:
        with open(os.path.join(DIR, "closed")) as f:
            return "the gate is closed: " + f.read().strip()
    except FileNotFoundError:
        pass
    free = e("HEAVY_FAKE_FREE")
    if free is None:
        w = [l.split(":")[1] for l in said("memory_pressure", "-Q").splitlines() if "free percentage" in l]
        free = w[0].strip().rstrip("%") if w else "100"
    level = e("HEAVY_FAKE_LEVEL") or said("sysctl", "-n", "kern.memorystatus_vm_pressure_level").strip() or "1"
    out = float(e("HEAVY_FAKE_OUT") or out_per_second())
    if int(level) >= 2:
        return "memory is tight: macOS's pressure level is %s" % level
    if float(free) < FREE:
        return "memory is tight: %s %% free" % free
    if out > OUT:
        return "memory is tight: %.0f MB a second are being swapped out" % out
    return ""


def slot(i):
    return os.path.join(DIR, "slot%d.json" % i)


def put(path, d):
    tmp = path + ".%d" % os.getpid()
    with open(tmp, "w") as f:
        json.dump(d, f)
    os.replace(tmp, path)


def free_slots():
    out = []
    for i in range(N):
        r = read(slot(i))
        if r is None or not holds(r["pid"], slot(i)):
            out.append(i)
    return out


STALE = float(os.environ.get("HEAVY_STALE", "60"))


def fresh(path, r):
    """Does who waits there still look after its ticket? (It touches it every time it looks; older gates did not: they count for half an hour.)"""
    try:
        return time.time() - os.path.getmtime(path) < (STALE if r.get("hb") else 1800.0)
    except FileNotFoundError:
        return False


def line(q):
    """The tickets of those who wait there and are alive, oldest first."""
    out = []
    for n in sorted(os.listdir(q)) if os.path.isdir(q) else []:
        if not n.endswith(".json"):
            continue
        p = os.path.join(q, n)
        r = read(p)
        if r is None:
            continue
        if not holds(r["pid"], p):
            try:
                os.remove(p)
            except FileNotFoundError:
                pass
        elif fresh(p, r):
            out.append(n)
    return out


def first(ticket):
    """Is this ticket the oldest one of its line?"""
    l = line(os.path.dirname(ticket))
    return bool(l) and l[0] == os.path.basename(ticket)


def held(short):
    """How many slots are held by jobs of this kind."""
    n = 0
    for i in range(N):
        r = read(slot(i))
        if r and holds(r["pid"], slot(i)) and bool(r.get("short")) == short:
            n += 1
    return n


def who():
    out = []
    for i in range(N):
        r = read(slot(i))
        if r and holds(r["pid"], slot(i)):
            out.append("slot %d: %s since %s: %s%s" % (i, r["pid"], r["since"], "(short) " if r.get("short") else "", r["what"]))
    for kind in ("queue_short", "queue"):
        q = os.path.join(DIR, kind)
        for n in sorted(os.listdir(q)) if os.path.isdir(q) else []:
            r = read(os.path.join(q, n))
            if r and alive(r["pid"]):
                out.append("waits%s: %s %s" % (" (short)" if kind != "queue" else "", r["pid"], r.get("what", "")))
    return out


def oldest(short):
    """When the one at the head of that line came (nothing: nobody waits there)."""
    l = line(os.path.join(DIR, "queue_short" if short else "queue"))
    return l[0] if l else ""


def room(short, want, head=False):
    """How many slots a job of this kind may take now: one is always kept for short jobs, one for long ones while one waits; the rest go to whoever has waited longer."""
    f = len(free_slots())
    if N < 2 or want >= N or head:
        return f
    theirs = oldest(not short)
    if held(not short) == 0 and (theirs or not short):
        f -= 1
    if held(short) >= 1 and theirs and theirs < oldest(short):
        return 0
    return f


def take(want, least, what, wait, short=False, head=False):
    """The numbers of the slots taken, or the reason why there are none."""
    q = os.path.join(DIR, "queue_short" if short else "queue")
    os.makedirs(q, exist_ok=True)
    me = os.path.abspath(__file__)
    made = os.path.getmtime(me)
    ticket = os.environ.pop("HEAVY_TICKET", "") or os.path.join(q, "%020d_%d.json" % (0 if head else time.time_ns(), os.getpid()))
    put(ticket, {"pid": os.getpid(), "what": what, "hb": 1})
    end, told, why = float(os.environ.pop("HEAVY_END", "") or time.time() + wait), False, ""
    again = False
    try:
        while True:
            try:
                os.utime(ticket)
            except FileNotFoundError:
                put(ticket, {"pid": os.getpid(), "what": what, "hb": 1})
            if os.path.exists(me) and os.path.getmtime(me) != made and time.time() - os.path.getmtime(me) > 2.0:
                # a new gate (and nobody is writing it just now): who waits goes on with it, at the same place in the line
                again = True
                os.execve(sys.executable, [sys.executable, me] + sys.argv[1:], dict(os.environ, HEAVY_TICKET=ticket, HEAVY_END=str(end)))
            why = "%d of %d slots are taken" % (N - len(free_slots()), N)
            if first(ticket):
                # (short and long ones have a line each: looking and taking is one step)
                with open(os.path.join(DIR, "lock"), "w") as lock:
                    try:
                        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                    except OSError:
                        time.sleep(min(EVERY, 0.2))
                        continue
                    f = free_slots()[:max(0, room(short, want, head))]
                    if len(f) >= least:
                        why = tight()
                        if not why:
                            got = f[:want]
                            for i in got:
                                put(slot(i), {"pid": os.getpid(), "what": what, "since": time.strftime("%H:%M:%S"), "short": short})
                            return got
            if time.time() >= end:
                return why
            if not told:
                print("heavy: waiting (%s)" % why, file=sys.stderr)
                told = True
            time.sleep(EVERY)
    finally:
        if not again:
            try:
                os.remove(ticket)
            except FileNotFoundError:
                pass


def give(got):
    for i in got:
        r = read(slot(i))
        if r and r["pid"] == os.getpid():
            try:
                os.remove(slot(i))
            except FileNotFoundError:
                pass


def main(a):
    if a[:1] == ["who"]:
        print("\n".join(who()) or "nobody")
        print(tight() or "memory is not tight")
        return 0
    if a[:1] != ["run"] or "--" not in a:
        print(__doc__)
        return 2
    k = a.index("--")
    opts, cmd = a[1:k], a[k + 1:]
    short = "--short" in opts
    head = "--first" in opts
    opts = [x for x in opts if x not in ("--short", "--first")]
    o = {"--slots": "1", "--least": "", "--what": " ".join(cmd)[:90], "--wait": "7200"}
    for i in range(0, len(opts) - 1, 2):
        if opts[i] not in o:
            print("heavy: what is %s?" % opts[i], file=sys.stderr)
            return 2
        o[opts[i]] = opts[i + 1]
    want = int(o["--slots"])
    least = int(o["--least"] or want)
    if os.environ.get("HEAVY_HELD"):
        return subprocess.run(cmd).returncode
    if want > N or least > want or least < 1:
        print("heavy: there are %d slots" % N, file=sys.stderr)
        return 2
    if short and want != 1:
        print("heavy: a short job has one slot", file=sys.stderr)
        return 2
    got = take(want, least, o["--what"], float(o["--wait"]), short, head)
    if isinstance(got, str):
        print("heavy: nothing was started (%s)" % got, file=sys.stderr)
        return 75
    p = None

    def stop(sig, _f):
        if p is not None and p.poll() is None:
            p.terminate()
        else:
            give(got)
            sys.exit(128 + sig)

    signal.signal(signal.SIGTERM, stop)
    try:
        p = subprocess.Popen(cmd, env=dict(os.environ, HEAVY_HELD="1", HEAVY_SLOTS=str(len(got))))
        try:
            return p.wait(SHORT if short else None)
        except subprocess.TimeoutExpired:
            print("heavy: not short (%.0f s): ended" % SHORT, file=sys.stderr)
            for sig in (signal.SIGTERM, signal.SIGKILL):
                for pid in family(p.pid)[::-1]:
                    try:
                        os.kill(pid, sig)
                    except ProcessLookupError:
                        pass
                try:
                    p.wait(10)
                    break
                except subprocess.TimeoutExpired:
                    pass
            return 124
    finally:
        give(got)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
