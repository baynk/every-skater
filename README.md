# Every Skater

A skateboarding game for the Mac. One invented place: the disused Light & Water station of Morrow Weir, in autumn. Two-minute runs, real gravity, grinds without magnets, sound cut from recordings of real skateboarding.

It was built in about a week from one prompt ([PROMPT.md](PROMPT.md)) by Claude Code working unattended, with Ryan Wright playing builds and saying what was wrong. It is free to take, change and improve.

![The title](docs/01_title.jpg)
![The turbine hall](docs/08_turbine_hall_light.jpg)
![A backside 540 by the weir](docs/13_backside_540_over_the_weir.jpg)
![The forebay basin](docs/06_forebay_basin.jpg)

## Play it

1. Download `Every-Skater.zip` from the [latest release](https://github.com/baynk/every-skater/releases/latest).
2. Read [INSTRUCTIONS.txt](INSTRUCTIONS.txt). The app is not signed, so macOS asks before the first start.
3. Apple silicon Mac. Keyboard or a standard gamepad.

Controls in short: `Space` jumps (hold, let go), `J` flips, `K` grabs, `L` locks on to edges, manuals and walls, `Q` `E` spin, `A` `D` steer, `W` or `Shift` pushes, `S` stops. `Tab` shows the controls in the game.

## Build it from source

You need Godot 4.7.2 (with the macOS export templates if you want an app) and Python 3.11.

```bash
git clone https://github.com/baynk/every-skater.git
cd every-skater
tools/get_assets.sh
godot --headless --path game --import
godot --path game
```

If the first `--import` ends with a crash at a font, run it once more; the second pass completes.

`tools/get_assets.sh` fetches the big files (850 MB: art, recordings, the figure, the level's shapes) from the release that `assets.lock` names, and checks every file against its checksum.

To make the app: `tools/build/export_mac.sh OUT_FOLDER`.

To run a test: `godot --headless --fixed-fps 60 --path game -s res://tests/run_tests.gd -- t180_speed.gd`.

## What is here

| Folder | What |
|---|---|
| `game/` | The game: source in `game/src`, tests in `game/tests` |
| `tools/` | Line search, the score cheater, level and figure builders, the film and measurement tools |
| `research/` | Measurements of real skating and of other games, complaints players have, source lists |
| `refs/` | Reference photographs (Wikimedia Commons, each credited in `refs/README.md`) |
| `SOURCES.md` | Every borrowed file: author, licence, link, what was changed |

## Where it is behind

Said plainly, from the last measurements:

- Movement beside the best skateboarding games is close but not clearly ahead: judges were split on masked comparisons.
- Airs hold one pose too long. The board can hide behind a folded body. Rolling between tricks is stiff.
- Grinding takes patience to learn.
- The new Fast speed (the default) was not judged by anybody. In the bowls and the pipe he can fly out by himself.
- Frame rate was about 80 a second in full screen on an M3 Pro, but the measurement was not clean.
- Some tools and tests expect folders (`rounds/`, `work/`) that held the first week's evidence and are not in this repository.

## Contributing

Issues and pull requests are welcome. Read [AGENTS.md](AGENTS.md) first: tests before code, no loosened limits, every borrowed file in `SOURCES.md`.

## Licence

Code and the material made for this project: MIT, see [LICENSE](LICENSE). Borrowed files keep their own licences, see [SOURCES.md](SOURCES.md). The name and logo of Every are Every's marks and are not covered. The details are in [NOTICE.md](NOTICE.md).
