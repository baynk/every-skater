# Pictures with nobody logged in at the screen

Since 18:01 on Nov 26 no program here can open a window (BLOCKED.md). Godot's embedded display draws the real game all the same: Metal,
Forward+, MetalFX, the cloth on the GPU, no window. `work/looks/ollie_m2_side.jpg`, made in a window at 16:52, made again this way is the same
file, byte for byte: new strips can be laid beside old ones.

`tools/play.py launch`, and all that starts the game through it, does it by itself where `launchctl managername` is not "Aqua", and says so in one
line. `--embedded` asks for it, `--window` keeps it from that.

## What works (each was run and looked at on Nov 26; the films with runs of two and of four seconds)

    tools/snap.sh NAME                                        # a frozen copy to film from; at the end: tools/snap.sh NAME drop
    export PLAY_PORT=79xx PLAY_GAME=$PWD/work/snap/NAME       # a port of your own

    # a move in the empty lot
    .venv/bin/python tools/play.py launch --godot --scene res://src/lot.tscn --state --size 960x540 --drive_idle=600
    .venv/bin/python tools/film_lot.py work/x/ollie.jpg --move ollie --orbit 90 --frames 60 --every 2 --cols 10 --width 260
    .venv/bin/python tools/play.py quit

    # a moment in the level from the game's own camera (with --stage=lot: the whole game in the lot)
    .venv/bin/python tools/play.py launch --godot --state --nosave=1 --drive_idle=600
    .venv/bin/python tools/film_main.py work/x/jump.jpg --start --place -33.9863 5.0 -36.9593 90 5 --do "step 20; hold space; step 24; release space" --n 60 --every 6
    .venv/bin/python tools/play.py quit

    # a moment of a saved run
    .venv/bin/python tools/film/tape_strip.py rounds/01/critic/tapes/run_12.json work/x/t.jpg --at 2.9 --n 96 --every 8 --port $PLAY_PORT --game $PLAY_GAME --quit

    # a saved run as a film with its sound (the options after -- end it with the run's last button)
    tools/video/render_tape.sh TAPE.json work/x/run.mp4 1280 720 -- --tape_stop=1 --tape_tail=0.5

    # an exported app (see below)
    .venv/bin/python tools/play.py launch --app PATH.app --state --nosave=1

    # a script (its path in the game, or on the disk)
    timeout 300 godot --embedded -d --ignore-error-breaks --audio-driver Dummy --path $PLAY_GAME --resolution 1280x720 -s res://... -- ... < /dev/null
    python3 tools/play.py how          # for shell scripts: the words up to --audio-driver Dummy, one a line, or those of a window where there can be one

## What to know

- **Size**: the one it is started with; nothing changes it later ("Embedded window can't be resized." in the log means that). A film
  (`--write-movie`) is always 1920x1080, whatever `--resolution` says: render_tape.sh scales it, and refuses what is not 16:9.
- **-d** is needed (without it: a crash at the start, says the world helper, who found all this), `--ignore-error-breaks` and stdin from /dev/null with it. A script error
  or an assert is printed with its backtrace and the game goes on (tried). The log has every warning of GDScript in it.
- **Sound**: films have it (`--write-movie` takes the mix; tools/tests/test_render_tape.py hears it). Otherwise `--audio-driver Dummy`, so that nothing comes out of
  the speakers of an empty room: CoreAudio does open its devices here (it names them all); nobody can say whether one hears it.
- **An exported app** says "Embedded mode is not supported in release builds." and leaves. So play.py plays its .pck with this Mac's Godot and says
  so: its scripts and art, not its program (`OS.has_feature("editor")` is true then).
- **Speed**: never over 120 pictures a second (paced), 35 to 120 with the Mac as busy as it is. A strip of 60 pictures takes 1 to 5 s. A film takes about 15 times as long as
  it is (2.4 s in 33 s, 4.7 s in 80 s, at a load of 45 to 50). It is no evidence for frame rates: GPU time reads 0, and it is not the screen's display.
  `tools/film/embedded_times.py` prints these numbers and the memory; the film test its own.
- **What it costs**: the lot 0.55 GB, the level 2.5 GB of memory for each game. Waiting for the next command it draws nothing. Take the lot where it will do, and quit.
  It is the same GPU: what NOTES.md says about tests that give it much work holds here too.
- **Ports**: a taken one is refused now (it talked to the other one's game before). A game that leaves at once is told, with its log.
- Not tried: with somebody logged in; more than two at a time.
- Still opening a window of their own: tools/level/plan.py, tools/art/nearlens.py, tools/art/times.py,
  tools/char/godot/run_check.sh, tools/film/ledge_film.sh, tools/measure/fps.py (which has to).

Any play of motion_audit by its name, and two copies of the game under each other: `tools/film/plain/` (Blender; not the game's own picture).

Tests: `tools/tests/test_embedded.py` (the port, the size, keys, strips, leaving), `tools/tests/test_render_tape.py` (a film of two seconds with sound).

## Two at a time

Everything that gives the graphics card work takes a turn: `.venv/bin/python tools/gpu.py run -- CMD ...` (it waits for one of two turns and
gives it back at the end; `gpu.py who`). `tools/play.py launch` does that by itself: the turn is the game's until it is gone, so quit as soon
as you have your pictures.
