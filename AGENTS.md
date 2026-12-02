# Every Skater: how to work in this repository

- The game is in `game/` (Godot 4.7.2, GDScript). The simulation runs at 120 ticks a second in `game/src/sim/skater_sim.gd`.
- Big files (art, recordings, the figure, the level's shapes) are not in git. Get them with `tools/get_assets.sh`, then `godot --headless --path game --import`.
- Write the test before the code it checks. Tests are in `game/tests/cases/`. Run one with
  `godot --headless --fixed-fps 60 --path game -s res://tests/run_tests.gd -- t180_speed.gd`.
- Do not loosen a threshold to pass a test. If a limit is wrong, say why in the commit that changes it.
- Saved runs ("tapes") must stay the same rides. A change to how he rides (pushing, carving, popping) needs a setting or a new tape field, as `Speed` did.
- Every borrowed file goes into `SOURCES.md` with author, licence and link. Nothing with a non-commercial or unknown licence.
- Every sound effect is cut from recordings of real skateboarding. Nothing synthesized.
- The look: nothing cartoonish, no graffiti fonts, no neon.
- `PROMPT.md` is the original brief. Do not edit it.
- Many tools and some tests name folders `rounds/` and `work/`. Those held the evidence of the first week and are not in this repository; such tools need their inputs made again.
