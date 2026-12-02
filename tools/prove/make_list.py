#!/usr/bin/env python3
"""The list of jobs (tools/prove/turns.sh) of an early run on a frozen copy:   tools/prove/make_list.py DEST [--a CHUNKS] > LIST
In this order: B whole, F, A on an even sample of CHUNKS chunks, planned lines searched anew, their set, its plays, why they do not land, D, the rest of A, E, found lines.
DEST: what tools/prove/freeze.sh has made. Everything goes on where it was stopped."""
import os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def jobs(dest, chunks=24):
    d = os.path.abspath(dest)
    o, l, n = d + "/out", d + "/level/", d + "/lines"
    g = "godot --headless%s --path " + d + "/game -s res://tests/prove/%s.gd -- %s"
    name = open(d + "/what.txt").read().split("commit ")[1].split()[0]
    s = n + "/jitter_set_planned_%s.json.gz" % name
    j = []

    def job(what, log, secs, cmd):
        j.append("%s | %s | %d | %s" % (what, log, secs, cmd))

    def prog(what, log, program, args, pace=""):
        job(what, log, 0, g % (pace, program, args))

    at = "--out %s --level %s --shard 0/1" % (o, l)
    prog("B", o + "/log_edges_0.txt", "prove_edges", at)
    job("F", o + "/log_drawn.txt", 400, "godot --headless --path %s/game -s res://tests/prove/prove_drawn.gd -- --out %s/rep" % (ROOT, d))
    prog("A_prepare", o + "/log_surfaces.txt", "prove_surfaces", "--out %s --level %s --prepare" % (o, l))
    prog("A_first", o + "/log_surfaces_0.txt", "prove_surfaces", at + " --chunks 0,%d" % chunks)
    sure = "--sure 6 --left 1.0 --each 12"
    prog("C_planned", o + "/sure/log_lines_0.txt", "find_lines", "--out %s/sure --level %s --shard 0/1 --mode search %s --total 2700 --round 270" % (o, l, sure))
    job("C_set", n + "/log_make.txt", 300, g % ("", "jitter_set", "--mode make --lines %s/sure --level %s --set %s --commit %s --n 91 %s" % (o, l, s, name, sure)))
    prog("C_plays", n + "/log_play.txt", "jitter_set", "--out %s/win --level %s --set %s --shard 0/1 --samples 20" % (n, l, s))
    for h in ("sight", "steered"):
        prog("C_why_" + h, n + "/log_why_%s.txt" % h, "why_lines", "--out %s/why --level %s --set %s --rows %s/win --hands %s --plays 4" % (n, l, s, n, h))
    job("t_p3again", d + "/p3again.txt", 400, "godot --headless --path %s/game -s res://tests/prove/run_prove_tests.gd -- test_a_line_planned_again" % ROOT)
    prog("D_40min", o + "/log_bots_0.txt", "exploit_bots", at + " --mode bots --total 2400")
    prog("D", o + "/log_bots_0.txt", "exploit_bots", at + " --mode bots --total 14400")
    prog("A_rest", o + "/log_surfaces_0.txt", "prove_surfaces", at)
    prog("D_bred", o + "/log_breed_0.txt", "exploit_bots", at + " --mode evolve --total 1200")
    prog("E_wild", o + "/log_wild_0.txt", "prove_wild", at + " --players 60")
    prog("E_falls", o + "/log_falls_0.txt", "prove_falls", at)
    prog("E_walls", o + "/log_walls_0.txt", "prove_walls", at)
    prog("E_session", o + "/log_session_0.txt", "prove_session", at + " --players 40", " --fixed-fps 60")
    prog("C_found", o + "/log_lines_0.txt", "find_lines", "--out %s --level %s --shard 0/1 --mode search --total 1200 --round 270" % (o, l))
    return j


if __name__ == "__main__":
    a = sys.argv[1:]
    for x in ("out/sure", "rep", "lines"):
        os.makedirs(os.path.join(a[0], x), exist_ok=True)
    print("\n".join(jobs(a[0], int(a[a.index("--a") + 1]) if "--a" in a else 24)))
