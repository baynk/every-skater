"""Small changes for the worse in the screens, the replay and the goals, one at a time: does the test that should notice say so?

  tools/snap.sh NAME; .venv/bin/python tools/ui/mutants.py work/snap/NAME OUT.json [t33 t34 ...]

Only in a frozen copy (never in game/): every change is taken back after its test. Another process must not use the copy meanwhile.
"""
import json
import os
import subprocess
import sys

# file, what stands there (once), what is put there instead, the test that should fail
MUTANTS = [
    ("src/game/goals.gd", "float(x.m) >= 0.9 * atlas.length(x.on)", "float(x.m) >= 0.0", "t33"),
    ("src/game/goals.gd", "return _any(\"grind\", func(x): return ids.has(x.on) and float(x.m) >= float(n.m))", "return _any(\"grind\", func(x): return ids.has(x.on))", "t33"),
    ("src/game/goals.gd", "return _any(\"grind\", func(x): return ids.has(x.on) and not (x.flips as Array).is_empty())", "return _any(\"grind\", func(x): return ids.has(x.on))", "t33"),
    ("src/game/goals.gd", "float((x.on as Dictionary).get(i, 0.0)) >= float(n.m)", "float((x.on as Dictionary).get(i, 0.0)) > 0.0", "t33"),
    ("src/game/goals.gd", "(not n.get(\"grab\", false) or not (x.grabs as Array).is_empty())", "true", "t33"),
    ("src/game/goals.gd", "return (n.on as Array).all(func(nm)", "return (n.on as Array).any(func(nm)", "t33"),
    ("src/game/goals.gd", "if x.k == \"grind\" and atlas.zone_of(x.on) == n.zone:", "if x.k == \"grind\":", "t33"),
    ("src/game/goals.gd", "\t\t\t\tif names.has(i.name):\n\t\t\t\t\treturn false\n", "", "t33"),
    ("src/game/goals.gd", "if score.falls == 0 and score.total >= int(g.need.n):", "if score.total >= int(g.need.n):", "t33"),
    ("src/game/goals.gd", "\tif score.free or off:\n\t\treturn\n\tfor g: Dictionary in list:", "\tfor g: Dictionary in list:", "t33"),
    ("src/game/goals.gd", "\t\t\tif n.get(\"flip\", false) and (x.flips as Array).is_empty():\n\t\t\t\tcontinue\n", "", "t33"),
    ("src/game/goals.gd", "if int(x.spin) < int(n.get(\"spin\", 0)):", "if false:", "t33"),
    ("src/game/goals.gd", "\t_parts_off()\n\t_clear()\n\t_since = 0.0", "\t_clear()\n\t_since = 0.0", "t33"),
    ("src/game/goals.gd", "float(x.m) >= float(n.get(\"m\", 0.0)) and (not", "(not", "t33"),
    ("src/game/goals.gd", "return _any(\"wall\", func(x): return ids.has(x.on) and float(x.m) >= float(n.m))", "return _any(\"wall\", func(x): return ids.has(x.on))", "t33"),
    ("src/game/goals.gd", "float(_roll.get(i, 0.0)) >= float(n.m)", "float(_roll.get(i, 0.0)) > 0.0", "t33"),
    ("src/game/goals.gd", "begins_with(\"Switch\")).size() >= int(n.n)", "begins_with(\"Switch\")).size() >= 0", "t33"),
    ("src/game/goals.gd", "\t\t\tif n.get(\"grab\", false) and (x.grabs as Array).is_empty():\n\t\t\t\tcontinue\n", "", "t33"),
    ("src/game/goals.gd", "\t\tif n.get(\"switch\", false) and not String(i.name).begins_with(\"Switch\"):\n\t\t\tcontinue\n", "", "t33"),
    ("src/game/goals.gd", " and _facts.any(func(x): return x.k in [\"air\", \"grind\"] and not (x.grabs as Array).is_empty())", "", "t33"),
    ("src/game/goals.gd", "return _any(\"manual\", func(_x): return true) and _any", "return _any", "t33"),
    ("src/game/goals.gd", "return int(l.value) >= int(n.n)", "return true", "t33"),
    ("src/game/goals.gd", "_facts = _facts.filter(func(x): return float(x.at) >= _since)", "pass", "t33"),
    ("src/game/goals.gd", "if e.get(\"why\", \"\") != \"bail\" and LineScore", "if LineScore", "t33"),
    ("src/game/goals.gd", "if _man_m > 1.6:", "if _man_m > 0.0:", "t33"),
    ("src/game/goals.gd", "or absf(float(x.at) - float(i.at)) > 0.05:", "or false:", "t33"),
    ("src/game/goals.gd", " and (n.get(\"all\", []) as Array).all(func(x): return z.has(x))", "", "t33"),
    ("src/game/goals.gd", "return spots.filter(func(i): return of.has(i)).size() >= int(n.n)", "return spots.size() >= int(n.n)", "t33"),
    ("src/game/goals.gd", "return spots.size() >= int(n.n)", "return true", "t33"),
    ("src/game/goals.gd", "return kinds.size() >= int(n.n)", "return kinds.size() >= 1", "t33"),
    ("src/game/goals.gd", "if not got.has(g.id) and met(g.need, l):", "if met(g.need, l):", "t33"),
    ("src/game/goals.gd", "return half - 180 if s < half - 60.0 else half", "return half", "t33"),
    ("src/ui/place_page.gd", "return (scores.get(\"gaps\", {}) as Dictionary).has(name)", "return true", "t34"),
    ("src/ui/place_page.gd", "return (scores.get(\"spots\", {}) as Dictionary).has(str(g))", "return false", "t34"),
    ("src/core/bindings.gd", "\t\t\tl[0] = had               # they change places", "\t\t\tpass", "t35"),
    ("src/core/bindings.gd", "if KEPT_KEYS.has(code) or not keys.has(action)", "if not keys.has(action)", "t35"),
    ("src/ui/options.gd", "AudioServer.set_bus_mute(i, v <= 0.001)", "pass", "t35"),
    ("src/main.gd", "\tgaps_before = (scores.gaps as Dictionary).duplicate()\n\thud.known_gaps = gaps_before", "\tgaps_before = (scores.gaps as Dictionary).duplicate()", "t39"),
    ("src/main.gd", "\tvar fresh: Array = []\n\tfor g in sc.gaps_banked:", "\tvar fresh: Array = []\n\tfor g in sc.gaps_landed:", "t39"),
    ("src/main.gd", "\tvar new := false\n\tfor g in sc.gaps_banked:", "\tvar new := false\n\tfor g in sc.gaps_landed:", "t39"),
    ("src/ui/dissolve.gd", "\treturn also\n", "\treturn maxf(also, old())\n", "t38"),
    ("src/game/practice.gd", "\tsession.leave_line()\n\tsession.place_at(", "\tsession.place_at(", "t37"),
    ("src/ui/coach.gd", "const LATE_AFTER := 2", "const LATE_AFTER := 1", "t37"),
    ("src/ui/watch_view.gd", "replay.by_hand = dir != 0 and not replay.paused", "replay.by_hand = false", "t32"),
    ("src/ui/hud.gd", "\t\treturn size.y - 96.0 - 44.0 * coach.text.count(\"\\n\") - 88.0", "\t\treturn size.y - 96.0", "t31"),
    ("src/game/film.gd", "\tfor d: Array in _due:\n\t\tevents.append([f[T], d[0], d[1]])", "\tfor d: Array in _due:\n\t\tevents.append([f[T] - 1.0 / 60.0, d[0], d[1]])", "t30"),
    ("src/game/run_log.gd", "if l.lost == lost and int(l.value) > int(out.get(\"value\", 0)):", "if int(l.value) > int(out.get(\"value\", 0)):", "t30"),
    ("src/ui/hud.gd", "\"base\": b, \"mult\": int(f.mult), \"t\": 0.0, \"lost\": false", "\"base\": b + 1, \"mult\": int(f.mult), \"t\": 0.0, \"lost\": false", "t31"),
    ("src/ui/hud.gd", "\t\t\tfell.out = float(fell.get(\"out\", 0.0)) + dt", "\t\t\tfell.out = 0.0", "t31"),
    ("src/game/replay.gd", "const CLEAR := 1.5 ", "const CLEAR := 0.1 ", "t30"),
    ("src/game/replay.gd", "now = minf(now + dt * float(SPEEDS[speed]), t1)", "now = minf(now + dt, t1)", "t30"),
    ("src/game/replay.gd", "\tif not paused and not by_hand:", "\tif not by_hand:", "t30"),
    ("src/ui/coach.gd", "if _walls >= WALLS and known.has(\"pop\") and not known.has(\"pump\") and asking != \"pump\":", "if false:", "t37_practice.gd:test_at_a_wall"),
    ("src/ui/coach.gd", "if _walls >= WALLS and known.has(\"pop\") and not known.has(\"pump\") and asking != \"pump\":", "if _walls >= 1 and known.has(\"pop\") and not known.has(\"pump\") and asking != \"pump\":", "t37_practice.gd:test_what_is_no_wall"),
    ("src/ui/coach.gd", "if _walls >= WALLS and known.has(\"pop\") and not known.has(\"pump\") and asking != \"pump\":", "if _walls >= WALLS and not known.has(\"pump\") and asking != \"pump\":", "t37_practice.gd:test_at_a_wall"),
    ("src/ui/coach.gd", "elif sim.curve_acc > CURVE and sim.up.y < STEEP and not _in_curve:", "elif sim.curve_acc > CURVE and not _in_curve:", "t37_practice.gd:test_what_is_no_wall"),
    ("src/ui/coach.gd", "elif sim.curve_acc > CURVE and sim.up.y < STEEP and not _in_curve:", "elif sim.curve_acc > CURVE and sim.up.y < STEEP:", "t37_practice.gd:test_what_is_no_wall"),
    ("src/ui/coach.gd", "if not known.has(l[0]) and int(_asked.get(l[0], 0)) < TWICE:", "if not known.has(l[0]):", "t37_practice.gd:test_what_is_not_done"),
    ("src/ui/coach.gd", "_t = REST - FIRST", "_t = REST - 1.4", "t37_practice.gd:test_the_first_ten"),
    ("src/ui/coach.gd", "\t_walls = 0\n\t_in_curve = false\n\t_wound = 0.0\n\t_count()", "\t_wound = 0.0\n\t_count()", "t37_practice.gd:test_what_is_no_wall"),
    ("src/game/run_log.gd", "elif e.e == \"land\" and e.get(\"vert\", false) and float(e.get(\"height\", 0.0)) > air:", "elif e.e == \"land\" and float(e.get(\"height\", 0.0)) > air:", "t30_replay.gd:test_the_highest_air"),
    ("src/game/run_log.gd", "elif e.e == \"land\" and e.get(\"vert\", false) and float(e.get(\"height\", 0.0)) > air:", "elif e.e == \"land\" and e.get(\"vert\", false):", "t30_replay.gd:test_the_highest_air"),
    ("src/game/run_log.gd", "\t_spots = {}\n\tair = 0.0\n\tair_on = 0\n", "\t_spots = {}\n", "t30_replay.gd:test_the_highest_air"),
    ("src/game/replay.gd", "if _wq.hit_n.y < 0.5 or _wet(_wq.hit_pos, 0.0):", "if _wq.hit_n.y < 0.5:", "t30_replay.gd:test_nobody_stands"),
    ("src/game/replay.gd", "\t\tif _wet(p):\n\t\t\treturn {\"why\": \"in the water\"}\n", "", "t30_replay.gd:test_no"),
    ("src/game/replay.gd", "p.y = maxf(p.y, _level(p) + OVER_WATER)", "pass", "t30_replay.gd:test_nobody_stands"),
    ("src/game/replay.gd", "var p := at_ + _way(_tip) * maxf(_rd, 0.05)", "var p := at_ + _way(_tip) * maxf(_rd, 1.2)", "t30_replay.gd:test_round_him"),
    ("src/game/replay.gd", "for t: float in TIPS:", "for t: float in [0.28]:", "t30_replay.gd:test_round_him"),
    ("src/game/practice.gd", "return \"push\" if s.loading else \"climb\"", "return \"crouch\" if s.loading else \"ride\"", "t37_practice.gd:test_the_keys_up"),
    ("src/game/practice.gd", "if e.get(\"vert\", false) and float(e.get(\"height\", 0.0)) > SPEAK:", "if float(e.get(\"height\", 0.0)) > SPEAK:", "t37_practice.gd:test_how_high"),
    ("src/ui/screens.gd", "if float(r.get(\"air\", 0.0)) >= AIR_TOLD:", "if float(r.get(\"air\", 0.0)) > 0.0:", "t36_pages.gd:test_result"),
    ("src/game/goals.gd", "\t\t\tvar ids := _of_kind(n, atlas)\n\t\t\treturn _any(\"air\",", "\t\t\tvar ids := _ids(n)\n\t\t\treturn _any(\"air\",", "t33_goals.gd:test_out_of_any"),
    ("src/ui/coach.gd", "const NEXT := 1.0 ", "const NEXT := -4.0 ", "t37_practice.gd:test_the_first_ten"),
    ("src/main.gd", "hud.lesson_fits())", "not hud.line_there())", "t37_practice.gd:test_the_first_ten"),
    # what is made ready behind the loading screen
    ("src/ui/hud.gd", "64 if b <= 0.0 else 76, Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 2, 0.55, 1.0 if b <= 0.0 else (64.0 + 12.0 * b) / 76.0)", "int(64 + 12.0 * b), Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 2)", "t45_ready.gd:test_a_number"),
    ("src/ui/hud.gd", "76 if b <= 0.0 else Ink.LARGE, Ink.CREAM.lerp(Color.WHITE, b), Ink.tab, 0, 0.55, 1.0 if b <= 0.0 else 76.0 * (1.0 + 0.35 * b * b) / Ink.LARGE)", "int(76 * (1.0 + 0.35 * b * b)), Ink.CREAM.lerp(Color.WHITE, b), Ink.tab)", "t45_ready.gd:test_a_number"),
    ("src/ui/hud.gd", "1.0 if b <= 0.0 else 76.0 * (1.0 + 0.35 * b * b) / Ink.LARGE)", "1.0)", "t45_ready.gd:test_a_number"),
    ("src/ui/ink.gd", "\tfor f: int in SMALLER:\n\t\tif f < size and f >= least and width(s, f, font) <= room:\n\t\t\treturn f\n\treturn least", "\treturn maxi(least, int(floor(size * room / width(s, size, font))))", "t45_ready.gd:test_type"),
    ("src/ui/ink.gd", "const SMALLER := [38, 36, 34, 32, 30, 28, 26, 24]", "const SMALLER := [24]", "t45_ready.gd:test_type"),
    ("src/ui/warm.gd", "\t\tvar sizes: Array = [k[2], k[3]] + Ink", "\t\tcontinue\n\t\tvar sizes: Array = [k[2], k[3]] + Ink", "t45_ready.gd:test_everything"),
    ("src/ui/warm.gd", "return [_title, _card, _pause, _result, _settings, _keys, _credits, _place, _district]", "return [_title, _card, _pause, _result, _settings, _keys, _credits, _place]", "t45_ready.gd:test_"),
    ("src/ui/warm.gd", "return [_title, _card, _pause, _result, _settings, _keys, _credits, _place, _district]", "return [_title, _card, _pause, _settings, _keys, _credits, _place, _district]", "t45_ready.gd:test_"),
    ("src/ui/warm.gd", "const FIGURES := \"0123456789,.:×- Time\"", "const FIGURES := \"0123456789,.:-\"", "t45_ready.gd:test_everything"),
    ("src/ui/warm.gd", "\t_main.hud.sample(0)\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\t_main.watch.sample(false)\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\ts.about = {}\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\ts.result = {}\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\ts.before_run = false\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\tInk.asked = null\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\t_put(_cover)\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/main.gd", "\t\twarm.lift.call_deferred()", "\t\tpass", "t45_ready.gd:test_it_leaves"),
    ("src/main.gd", "\twhile warm != null and not warm.over:\n\t\tawait get_tree().process_frame\n", "", "t45_ready.gd:test_it_leaves"),
    ("src/ui/warm.gd", "\t_main.screens._quiet = 1.0   #", "\tpass   #", "t45_ready.gd:test_keys"),
    ("src/main.gd", "\t\tscreens.progress = maxf(screens.progress, _loaded())", "\t\tscreens.progress = _loaded() if session == null else screens.progress", "t45_ready.gd:test_the_bar"),
    ("src/main.gd", "\treturn 0.75 + 0.25 * part", "\treturn part", "t45_ready.gd:test_the_bar"),
    ("src/ui/warm.gd", "\t\tif _wait < 0.0:\n\t\t\t_main.cut.fit()", "\t\tif false:\n\t\t\t_main.cut.fit()", "t45_ready.gd:test_another"),
    ("src/ui/warm.gd", "const SETTLED := 0.5 ", "const SETTLED := 0.0 ", "t45_ready.gd:test_another"),
    ("src/ui/warm.gd", "'`\\\"“”’", "'\\\"“”", "t45_ready.gd:test_no_sign"),
    # a film begins without holding anything up
    ("src/game/replay.gd", "\t_wait = 0.0 if _planned == 0 else -1.0", "\tplan(220000)\n\t_wait = -1.0", "t30_replay.gd:test_it_begins_without"),
    ("src/game/replay.gd", "\t_wait = 0.0 if _planned == 0 else -1.0", "\t_wait = -1.0", "t30_replay.gd:test_it_begins_without"),
    ("src/game/replay.gd", "\tif not on or _wait >= 0.0 or shot < 0 or not is_same(s, shots[shot]):\n\t\t_take(s)", "\t_take(s)", "t30_replay.gd:test_what_is_found"),
    ("src/game/replay.gd", "\t\t_take(shots[k])\n", "", "t30_replay.gd:test_what_is_found"),
    ("src/game/replay.gd", "_planned == 0 and _wait < WAIT and _opening:", "_planned == 0 and _opening:", "t30_replay.gd:test_it_begins_without"),
    ("src/game/replay.gd", "_planned == 0 and _wait < WAIT and _opening:", "_planned == 0 and _wait < WAIT:", "t30_replay.gd:test_it_begins_without"),
    # winding up
    ("src/ui/coach.gd", "if _wound >= WOUND and absf(", "if absf(", "t37_practice.gd:test_a_spin_is_one"),
    ("src/ui/coach.gd", "const WOUND := 0.5 ", "const WOUND := 0.2 ", "t37_practice.gd:test_a_spin_is_one"),
    ("src/ui/coach.gd", "if _wound >= WOUND and absf(float(e.get(\"spin\", 0.0))) >= SPUN:", "if _wound >= WOUND:", "t37_practice.gd:test_a_spin_is_one"),
    ("src/ui/coach.gd", "\tif sim.state == SkaterSim.S.AIR:\n\t\t_wound = sim.spin_wound\n", "", "t37_practice.gd:test_a_real_360"),
    ("src/game/practice.gd", "\tif _up and absf(s.spin_total) > SPUN:", "\tif absf(s.spin_total) > SPUN:", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "\tif _up and absf(s.spin_total) > SPUN:", "\tif _up:", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "if s.spin_wound > 0.9 else", "if s.spin_wound > 0.5 else", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "\t\t\t_down()\n\t\t\t_spun()\n\t\t\tlanded = String", "\t\t\t_down()\n\t\t\tlanded = String", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "\t\t\"lock\":\n\t\t\t_up = false\n", "", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "\tspin = \"\"\n\t_load = false", "\t_load = false", "t37_practice.gd:test_how_far"),
    ("src/game/practice.gd", "[turn, \"hold it too: wind up\"], ", "", "t37_practice.gd:test_the_keys_of"),
    ("src/ui/hud.gd", "or why != \"Landed sideways\":", "or false:", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "if s.takeoff_kind != \"pop\" or ", "if ", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "s.takeoff_up.y <= 0.8 or ", "", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "s.spin_wound >= 0.5 or ", "", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "s.turn_rel > TURN_LET or ", "", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "absf(s.spin_total) < SPUN_FROM or ", "", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", " or absf(s.spin_total) > SPUN_TO:", ":", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "\"turn_r\" if s.spin_total > 0.0 else \"turn_l\"", "\"turn_r\"", "t31_hud.gd:test_a_360"),
    ("src/ui/hud.gd", "return Ink.fit(tip, 28, Ink.cond, _room() - after - TIP)", "return 28", "t31_hud.gd:test_a_360"),
    ("src/ui/coach.gd", "const PLACE_S := 3.0", "const PLACE_S := 1.0", "t37_practice.gd:test_who_comes"),
    ("src/ui/coach.gd", "absf(d.cross(p.way)) < PLACE_ASIDE", "absf(d.cross(p.way)) < 30.0", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "v.normalized().dot(p.way) > PLACE_COS and ", "", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "if v.length() < PLACE_V or not known.has(\"pop\"):", "if v.length() < PLACE_V:", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "if v.length() < PLACE_V or not known.has(\"pop\"):", "if not known.has(\"pop\"):", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", " and absf(p.at.y - sim.pos.y) < PLACE_UP", "", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "if not known.has(p.name) and along", "if along", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "if p != \"\" and int(_told.get(p, 0)) < PLACE_TIMES:", "if p != \"\":", "t37_practice.gd:test_the_guide"),
    ("src/ui/coach.gd", "\t\t\tif p.group == int(e.get(\"group\", -1)):\n\t\t\t\t_learned(p.name)\n", "\t\t\t_learned(p.name)\n", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "elif PLACES.has(asking) and _at_place(sim) != asking:", "elif false:", "t37_practice.gd:test_who_comes"),
    ("src/ui/coach.gd", "elif (may or on) and free and sim.state", "elif (may or on) and sim.state", "t37_practice.gd:test_who_is"),
    ("src/ui/coach.gd", "return asking == \"late\" or PLACES.has(asking)", "return asking == \"late\"", "t37_practice.gd:test_who_comes"),
    ("src/game/goals.gd", " and (not n.get(\"flip\", false) or not (x.flips as Array).is_empty()))", ")", "t33_goals.gd:test_a_flip"),
    ("src/ui/warm.gd", "return str(settings.get(\"ready\", \"\")) != stamp()", "return false", "t45_ready.gd:test_which"),
    ("src/ui/warm.gd", "return str(settings.get(\"ready\", \"\")) != stamp()", "return str(settings.get(\"ready\", \"\")) == \"\"", "t45_ready.gd:test_which"),
    ("src/main.gd", "screens.first = DisplayServer.get_name() != \"headless\" and Warm.is_first(settings)", "screens.first = Warm.is_first(settings)", "t45_ready.gd:test_which"),
    ("src/main.gd", "\t\tsettings.ready = Warm.stamp()\n", "", "t45_ready.gd:test_which"),
    ("src/ui/screens.gd", "\tif the_first:\n", "\tif true:\n", "t36_pages.gd:test_while"),
    ("src/ui/screens.gd", "boot(ci, size, progress, first)", "boot(ci, size, progress)", "t36_pages.gd:test_while"),
    ("src/game/attract.gd", "\t_main.session.goals.off = on\n", "", "t52_title.gd:test_nothing_of"),
    ("src/game/attract.gd", "\ton = not _usable().is_empty()\n\t_main.session.goals.off = on\n\tOptions.to_sound(_main.settings, back())", "\ton = not _usable().is_empty()\n\t_main.session.goals.off = on", "t52_title.gd:test_how_loud"),
    ("src/game/attract.gd", "\tt = STILL\n\t_ahead_of(_next)", "\tt = 0.0\n\t_ahead_of(_next)", "t52_title.gd:test_in_turn"),
    ("src/game/attract.gd", "\ts.begin(s.start_info.at, 1.0e9)\n\ts.running = false\n\ts.listening = false\n\ts.anim.visible = false\n\n\nfunc _usable", "\ts.running = false\n\ts.listening = false\n\ts.anim.visible = false\n\n\nfunc _usable", "t52_title.gd:test_nothing_of"),
    ("src/game/attract.gd", "if to - from >= LEAST - 0.001:", "if to - from >= 0.0:", "t52_title.gd:test_the_list"),
    ("src/game/attract.gd", "\t\tif _fell:\n\t\t\t_left[playing] = true\n", "\t\tif _fell:\n", "t52_title.gd:test_one_that_falls"),
    ("src/game/attract.gd", "\t\t\ts.step(TICK, false)\n", "\t\t\ts.step(TICK, true)\n", "t52_title.gd:test_a_part"),
    ("src/game/attract.gd", "const AHEAD := 12 ", "const AHEAD := 5000 ", "t52_title.gd:test_a_part"),
    ("src/game/attract.gd", "\tc.rotate_object_local(Vector3.UP, atan(", "\tc.rotate_object_local(Vector3.UP, 0.0 * atan(", "t52_title.gd:test_somebody"),
    ("src/game/attract.gd", "\tif on and e.e == \"bail\":", "\tif false:", "t52_title.gd:test_one_that_falls"),
    ("src/game/attract.gd", "\ts.cam.snap()\n", "", "t52_title.gd:test_somebody"),
    ("src/game/attract.gd", "\ts.begin(list[i].at, 1.0e9)\n", "\ts.begin(list[i].at, 120.0)\n", "t52_title.gd:test_in_turn"),
    ("src/main.gd", "\tif session == null or attract.on:\n\t\treturn false\n", "\tif session == null:\n\t\treturn false\n", "t52_title.gd:test_nothing_of"),
    ("src/game/goals.gd", "var off := false", "var off := false:\n\tset(_v):\n\t\tpass", "t52_title.gd:test_nothing_of"),
    ("src/game/session.gd", "\t\tif told:\n", "\t\tif true:\n", "t52_title.gd:test_a_part"),
    ("src/ui/screens.gd", "const CLICK := 0.30 ", "const CLICK := 0.0 ", "t53_hands.gd:test_a_click"),
    ("src/ui/screens.gd", "if b != null and b.pressed and now and b.button_index == MOUSE_BUTTON_RIGHT:", "if b != null and b.pressed and now and false:", "t53_hands.gd:test_a_click"),
    ("src/ui/screens.gd", "int(h[1]) >= 0 and int(h[1]) != sel:\n\t\t\tsel = h[1]", "int(h[1]) >= 0 and int(h[1]) != sel:\n\t\t\tsel = sel", "t53_hands.gd:test_every_line"),
    ("src/ui/screens.gd", "return visible and not page in [\"\", \"boot\"] and _arrow > 0.0", "return visible and _arrow > 0.0", "t53_hands.gd:test_the_arrow"),
    ("src/ui/screens.gd", "\t\t_scroll(d * 72.0)\n", "\t\t_scroll(-d * 72.0)\n", "t53_hands.gd:test_the_wheel"),
    ("src/ui/screens.gd", "\telif h[2] in [\"-\", \"+\"]:", "\telif false:", "t53_hands.gd:test_settings_by"),
    ("src/ui/screens.gd", "\tif not visible or page in [\"\", \"boot\"] or _quiet > 0.5:\n", "\tif not visible or page in [\"\"] or _quiet > 5.0:\n", "t53_hands.gd:test_not_while"),
    ("src/ui/place_page.gd", "\t\t\tif left and rows[i].k == \"start\":", "\t\t\tif left:", "t53_hands.gd:test_goals"),
    ("src/ui/place_page.gd", "\t\tif _back.has_point(e.position):", "\t\tif false:", "t53_hands.gd:test_goals"),
    ("src/ui/watch_view.gd", "\t\t_pulled = b.pressed and r.has_point(e.position)", "\t\t_pulled = b.pressed", "t53_hands.gd:test_the_line"),
    ("src/ui/watch_view.gd", "\treplay.paused = true\n\treplay.seek(lerpf", "\treplay.seek(lerpf", "t53_hands.gd:test_the_line"),
    ("src/main.gd", "\tif mode in [\"run\", \"practice\"]:\n\t\tgo(\"pause\")\n\telif mode == \"watch\" and", "\tif mode in [\"run\"]:\n\t\tgo(\"pause\")\n\telif mode == \"watch\" and", "t53_hands.gd:test_who_goes"),
    ("src/main.gd", "\tif not waits or session == null:", "\tif session == null:", "t53_hands.gd:test_who_goes"),
    ("src/main.gd", "\tif not there and Controls.last_device_pad:", "\tif not there:", "t53_hands.gd:test_a_gamepad"),
    ("src/main.gd", "\telif mode == \"watch\" and not session.replay.paused:", "\telif mode == \"watch\":", "t53_hands.gd:test_a_line"),
    ("src/ui/place_page.gd", "const BEYOND := 9.0 ", "const BEYOND := 90.0 ", "t34_place.gd:test_the_marks"),
    ("src/ui/place_page.gd", "\tfor p in _of_row():\n\t\tif not r.grow(-1.5).has_point(p):\n\t\t\tr = r.merge(Rect2(p, Vector2.ZERO).grow(2.5))\n", "", "t34_place.gd:test_what_the_cursor"),
    ("src/ui/place_page.gd", "\t\t\t_ways_of(o, atlas.gaps[r.ref])\n", "\t\t\tpass\n", "t34_place.gd:test_what_the_cursor"),
    ("src/ui/plan_view.gd", "\treturn minf(a, 0.60) if district else a", "\treturn a", "t34_place.gd:test_what_is_white"),
    ("src/core/keep.gd", "\t\tif whole:\n\t\t\tDirAccess.rename_absolute(beside, f[0])\n\t\telse:\n\t\t\tDirAccess.remove_absolute(beside)\n", "\t\tpass\n", "t54_kept.gd:test_whole"),
    ("src/core/keep.gd", "\t\tvar beside: String = f[0] + \".new\"", "\t\tvar beside: String = f[0]", "t54_kept.gd:test_whole"),
    ("src/core/keep.gd", "\tDirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path.get_basename() + \"_unread.\" + path.get_extension()))\n", "", "t54_kept.gd:test_what_cannot"),
    ("src/core/keep.gd", " and j.data is Dictionary:\n", ":\n", "t54_kept.gd:test_what_cannot"),
    ("src/core/keep.gd", "static func write(files: Array, soon := false) -> void:\n\twait()\n", "static func write(files: Array, soon := false) -> void:\n", "t54_kept.gd:test_beside"),
    ("src/main.gd", "\t\tif session.score.lines.size() > noted and _note_found():\n\t\t\t_save_files(true)\n", "", "t54_kept.gd:test_a_banked"),
    ("src/main.gd", "\t\tif session.score.lines.size() > noted and _note_found():\n", "\t\tif session.score.lines.size() > noted:\n\t\t\t_note_found()\n", "t54_kept.gd:test_a_banked"),
    ("src/main.gd", "\t\tnew = new or not scores.gaps.has(g)\n", "", "t54_kept.gd:test_a_banked"),
    ("src/main.gd", "\tgaps_before = (scores.gaps as Dictionary).duplicate()\n", "\tgaps_before = scores.gaps\n", "t54_kept.gd:test_new_in"),
    ("src/main.gd", "\t\t\t\tsettings.list = \"On\" if practice.show else \"Off\"\n", "", "t54_kept.gd:test_the_list"),
    ("src/main.gd", "\tpractice.show = settings.list == \"On\"\n", "", "t54_kept.gd:test_the_list"),
    ("src/core/bindings.gd", "first_keys(a).filter(func(c): return not used.has(c)))", "first_keys(a))", "t35_settings.gd:test_a_key"),
    ("src/core/bindings.gd", " and not KEPT_KEYS.has(int(x)) and not used.has(int(x)):", " and not KEPT_KEYS.has(int(x)):", "t35_settings.gd:test_spoilt"),
    ("src/core/bindings.gd", "_is_pad(p[a]) and not used.has(p[a]):", "_is_pad(p[a]):", "t35_settings.gd:test_spoilt"),
    ("src/core/bindings.gd", "first_pad(a) if not used.has(first_pad(a)) else \"\")", "first_pad(a))", "t35_settings.gd:test_spoilt"),
    ("src/core/bindings.gd", "\t\t\tif keys[l[0]].is_empty():", "\t\t\tif false:", "t35_settings.gd:test_spoilt"),
    ("src/core/bindings.gd", "\t\t\tif pads.get(l[0], \"x\") == \"\" and", "\t\t\tif false and", "t35_settings.gd:test_spoilt"),
]


def main():
    args = sys.argv[1:]
    first = 0
    if "--from" in args:                        # the first so many have been tried already
        i = args.index("--from")
        first = int(args[i + 1])
        del args[i:i + 2]
    root, to, only = args[0].rstrip("/"), args[1], [x[:3] for x in args[2:]]
    if os.path.basename(root) == "game" or not os.path.exists(os.path.join(root, "project.godot")):
        sys.exit("a frozen copy, please: tools/snap.sh")
    rows = []
    for f, a, b, t in MUTANTS[first:]:
        if only and t[:3] not in only:
            continue
        p = os.path.join(root, f)
        s = open(p).read()
        row = {"file": f, "what": a, "instead": b, "test": t}
        rows.append(row)
        if s.count(a) != 1:
            row["said"] = "stands there %d times: the list is out of date" % s.count(a)
            print(row["said"], t, f, repr(a[:60]), flush=True)
            continue
        open(p, "w").write(s.replace(a, b))
        try:
            r = subprocess.run(["godot", "--headless", "--fixed-fps", "60", "--path", root, "-s", "res://tests/run_tests.gd", "--", t], capture_output=True, text=True, timeout=900)
            said = r.stdout + r.stderr
        except subprocess.TimeoutExpired:
            said = "FAIL took too long"
        finally:
            open(p, "w").write(s)
        row["fails"] = [x.split()[1].split(":")[-1] if len(x.split()) > 1 else x for x in said.split("\n") if x.startswith("FAIL")]
        row["said"] = "noticed" if row["fails"] else "not noticed"
        print(row["said"], t, f, repr(a[:60]), row["fails"][:3], flush=True)
    n = sum(r["said"] == "noticed" for r in rows)
    json.dump({"tried": len(rows), "noticed": n, "rows": rows}, open(to, "w"), indent=1)
    print("%d of %d noticed" % (n, len(rows)))


if __name__ == "__main__":
    main()
