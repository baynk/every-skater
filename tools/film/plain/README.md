# Pictures of a move without Godot drawing anything

Begun when nothing could be drawn here at all. Since then the real game is drawn without a window (tools/film/EMBEDDED.md): **that is the one to judge
by.** This one is kept for three things the other does not do: it draws any play of `tests/motion_audit.gd` by its name, it lays two copies of the game
under each other (`--against`), and it writes the time, the state and what happened into each picture.

The game's own code plays the move headless (dump.gd: bones, board and cloth as they are skinned, 60 times a second), Blender draws it (draw.py).
Two to four pictures a second once it is going; a strip of 12 takes 14 to 25 s with the Mac at a load of 50.

    tools/snap.sh NAME                                            # a frozen copy; at the end: tools/snap.sh NAME drop
    P=".venv/bin/python tools/film/plain/plain.py"
    $P --list --snap NAME                                         # the moves there are: the lot's (tools/film_lot.py) and motion_audit's
    $P work/x/a.jpg --snap NAME --move ollie --side --from pop-0.2 --every 4 --frames 12 --cols 6
    $P work/x/b.jpg --snap NAME --move "ledge board" --close --orbit 60 --from lock --every 6 --frames 6 --cols 6
    $P work/x/c.jpg --snap NEW --against OLD --move push --side --from push --every 5 --frames 6 --cols 6
    $P work/x/d.jpg --snap NAME --tape rounds/01/critic/tapes/run_12.json --from 0.9 --secs 1.2 --cam game --every 8 --cols 5
    $P work/x/e.mp4 --snap NAME --move ollie --side --from pop-0.2 --secs 0.6 --mp4

`--from` is in seconds, or what happened and how long before or after: `pop-0.1`, `lock`, `land#2+0.2`. It prints what happened and when.

What it is not: the light, the ground and the colours are its own, the level is its bare shapes, and **the cloth hangs as it is skinned** (written into the first
picture): the game's cloth on the graphics card does not run, so how shirt and trousers move cannot be judged here.

Each of the lines above was run and looked at on Nov 26; `--pair`, `--goofy`, `--radius`, `--cloth`, `--checks` and other engines were not.
At most four of its Godots and two of its Blenders run at a time (work/plain/slot_*), the others wait. Test: `test_plain.py NAME`.
