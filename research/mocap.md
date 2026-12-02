# Motion capture: what is free, what is here, how good it is

Everything below was downloaded without an account, payment or accepted terms. Total on disk 409 MB in
`assets_src/mocap/`. Fetch again with `tools/char/fetch_mocap.py`. The full list of clips with frame counts, frame rates,
hip heights, head height and distance travelled is made by script:

- `research/mocap_index.tsv` (443 BVH clips, 107 minutes; `tools/char/mocap_index.py`)
- `research/mocap_index_rocketbox.tsv` (44 FBX clips; `tools/char/mocap_fbx_index.py`)

## In one paragraph

There is no free motion capture of anyone on a skateboard, surfboard, snowboard or balance board. I looked; what exists is
sold (Motion Capture Orlando pack, a Gumroad "Basic Skateboard Mocap Data" pack). So board movement has to come from the film
tracking already in this project plus hand keys. Everything off the board is well covered: CMU for get-ups, falls, stumbles
and jumps; Rocketbox for the friends who stand, sit, film, drink, text, clap and cheer; TH Koeln for landings from a height,
vaults and celebrations; 100STYLE for long clean idles and walks; ACCAD for clean transitions.

## Licences

| Set | Licence | Where it says so | Use in a game | Notes |
|---|---|---|---|---|
| CMU Graphics Lab (cgspeed BVH conversion by Bruce Hahne, mirror github.com/una-dinosauria/cmu-mocap) | CMU's own: "This data is free for use in research and commercial projects worldwide" (quoted in READMEFIRST.txt, which adds no further restriction) | https://mocap.cs.cmu.edu and READMEFIRST.txt in the mirror | yes | do not resell the raw data. Acknowledgement asked for: "The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217." |
| TH Koeln / Cologne Game Lab mocap | CC BY 4.0 | https://mocap.web.th-koeln.de/about.php | yes, with credit | BVH straight from the site |
| Microsoft Rocketbox animations | MIT | https://github.com/microsoft/Microsoft-Rocketbox/blob/master/LICENSE.md | yes, keep the notice | hand-finished, loops, same skeleton as the avatars |
| OSU ACCAD open motion data | CC BY 3.0 | https://accad.osu.edu/research/motion-lab/mocap-system-and-data | yes, with credit | mostly 30 fps |
| 100STYLE (Mason, Starke, Komura 2022) | CC BY 4.0 | https://zenodo.org/records/8127870 | yes, with credit | 60 fps, one actor |

Left out on purpose: LaFAN1 (CC BY-NC-ND), Bandai Namco (CC BY-NC), SFU (non-commercial), AMASS/SMPL (registration),
BONES-SEED (gated on Hugging Face), Mixamo (account). HDM05 (CC BY-SA 3.0) is usable but share-alike; not needed.

## Pick list for this game

CMU is 120 fps, frame 0 is an added T pose (skip it). Numbers in brackets are seconds.

**Get up after a slam**

| From | Use | Others |
|---|---|---|
| back | `cmu_bvh/140_08` (7.5): lies, sits up, pushes off the left hand, squats, stands | `140_09` (6.8), `139_18` (7.1) |
| face down | `cmu_bvh/140_01` (6.9): press-up, one knee, stands | `140_02` (7.8) |
| side | `cmu_bvh/140_03` (8.5) | `140_04` (9.2) |
| sprawled, quicker | `cmu_bvh/139_16` (5.4), `139_17` (6.0) | `77_16/17/18` are the same data as 139_16/17/18; ACCAD `Male1_A10_LieToCrouch` (6.5), `Male2_A10` (4.6) |

They are careful, full-length get-ups. For a two-minute run cut them to about 1.2 to 1.8 s (start at the push-off, play at 1.5x).

**Falls and tumbles** (for blending into and out of the ragdoll, and for hand poses): `90_16` fall on face (6.0), `90_17`
banana-peel slip on to the back (5.0), `90_18` rug pulled from under him (3.3), `90_12`, `90_13` back flip twist to fall (6.9, 7.7),
`85_15` falls out of a twist (11.0), `85_07` "KickFlipStumble" (8.0; a gymnast's kick, not a skateboard), `90_01` backward
roll (6.6); TH Koeln `Take_2015-11-25_03.02.43_PM_getsShot` tumble to ground (7.7), `Take_2016-01-05_03.43.20_PM` forward
roll (6.4), `Take_2014-12-16_03.16.30_PM` topples from a handstand (6.8).

**Stumble and run out**: `104_13` (4.6), `91_59` small stumble in a spin (2.6), TH Koeln `Take_2014-12-16_10.20.06_AM` far jump
with a stumble on landing (5.8), `Take_2016-01-06_11.21.20_AM` trips while walking crouched (9.3); `143_02` run to stop (1.7);
100STYLE `Drunk_FR` (71 s of lurching run) for spare steps.

**Jump down and land**: TH Koeln `Take_2015-11-25_03.07.43_PM_superman` jumps down, lands, cushions (6.7; hips drop to 0.53 m),
`Take_2019-01-08_hindernis2` climbs up and jumps down (10.0), `Take_2019-01-09_G5_Sprung`, `G5_Sprung2` vault a table (7.1, 9.0);
CMU `13_39` (2.9), `16_03` high jump (3.4), `143_06` heights (3.3), `118_01`, `118_10`; turning in the air `75_06` 180 (6.1), `75_08`
360s (9.3), `143_08` and `141_06` twists.

**Balance** (nearest thing to a board): `89_06` beam (34.2), `90_24`, `90_25` mounting and walking a ball (6.6, 10.6), `49_18`, `49_19`
one leg with arms out (9.2, 8.0), `02_04` jump and balance (4.0), `132_23` hopping on the left foot (6.2), 100STYLE `Balance_ID`, `Balance_FW`
(31 s, 228 s, arms out as on a kerb). Useful for what arms do while balancing; the feet are wrong for a board.

**Crouch, squat, duck**: `139_09` ducking (8.2, hips to 0.42 m), `136_10` crouched walk, TH Koeln crouch down and up
(`Take_2014-12-16_11.16.46_AM`, `03.27.48_PM`), ACCAD `*_A07/A7_Crouch`, `B24/B25`, `C26` run to crouch, Rocketbox `m_crouch_in/idle/out/gestic`,
100STYLE `Crouched_ID` (27 s).

**Walk and run**: walk `142_04` (31.1), `91_12`, `91_23` (cool walks 18.5, 22.2), `143_29` pacing (9.0), 100STYLE `Neutral_FW`, `HandsInPockets_FW`;
run `09_01`, `16_35`, `143_01` (one cycle), `143_03` start, `143_02` stop, 100STYLE `Neutral_FR`, `Rushed_FR`; Rocketbox `m_walk_cool_01`, `m_run_stop`.

**Idle standing**: `139_02` shifting weight (7.8), `137_28` waiting, turns and looks about (31.0), `141_20` waiting (6.4), 100STYLE `Neutral_ID` (35), `HandsInPockets_ID` (35),
`ArmsFolded_ID` (31), `Proud_ID`, `LeanBack_ID`; Rocketbox `m_idle_neutral_01/03/04`, `m_idle_breathe_01`, `m_idle_look_around_01/03`, `m_idle_waiting_01` (47),
`m_idle_shake_leg_01`, `m_idle_scratch_head_01`, `m_idle_stretch_arms_01`. CMU `140_06`, `140_07` are called "Idle" but are a wary half-crouch: not for friends.

**Sitting**: on the ground `82_05` (18.7, hips 0.15 m, the one for a ledge or kerb); sit down and get up `143_18` (6.3); chair or ledge
Rocketbox `m_sit_chair_idle_relaxed_01` (36), `m_sit_table_idle_*`, `m_sit_table_gestic_thoughtful` (hips 0.58 m), `m_sit_down_table_left`, `m_sit_stand_up_table_left`;
TH Koeln `Take2017-01-11_02.34.54PM` (45.6).

**Clap and cheer**: Rocketbox `m_claphands_01/02` (7.0, 14.0), `m_cheer_01/02/03` (24.6, 22.8, 4.2), `m_gestic_laugh_loud`; TH Koeln
`Take2018-01-17_12.13.12AM` goal celebration (9.6), `Take_2014-12-16_10.23.53_AM` shouting and jumping (15.4), `Take_2016-01-06_12.20.20_AM` (13.6), `G5_froehlich` (12.5).

**Phone, filming, drinking, talking**: Rocketbox `m_cell_phone_textmessage` (34.5), `m_cell_phone_listen_01`, `m_cell_phone_talk_01`, `m_take_picture` (8.5),
`m_drink_drinking`, `m_drink_idle`, `m_headphones_idle`, `m_gestic_talk_cool` (45.7), `m_gestic_listen_neutral_01`, `m_gestic_shrug_01`; TH Koeln `G3_Cafe_02` talking (38.4).

## Quality, honestly

- **CMU**: old optical capture. Get-ups and falls are real and heavy, which is why they are worth the trouble. Faults: no
  fingers, feet slide a little, ankles and toes are noisy, the trunk of the cgspeed skeleton puts the hip joints about 8 cm in front of the spine root,
  and lying bodies float or sink by a few centimetres. All of that has to be cleaned per clip; the retarget script does it.
- **Rocketbox**: cleanest of all, 30 fps, fingers animated, made to loop, a little stiff. Best for background people.
- **TH Koeln**: student capture, 60 or 120 fps, no fingers, energetic acting. Good landings. Check each clip for wobble in the arms.
- **100STYLE**: very clean legs, 60 fps, one actor, exaggerated styles; fingers absent.
- **ACCAD**: clean, plain, mostly 30 fps. Two "lie" clips (`Female1_A09_LieT2`, `Male1_A9_LieDown`) have broken heads (head height -6.1 and -1.2 m): do not use.

## Test retarget on to the hero skeleton

`tools/char/hero/retarget.py` (numpy only) puts a BVH on the hero:

1. bones are matched by name (tables for the CMU, TH Koeln, 100STYLE and ACCAD namings; only CMU has been run);
2. the source T pose is straightened to the hero's (CMU arms are 8 degrees low) and world rotations are copied across;
3. hip height and travel scale with leg length; legs then reach the source ankles by two-bone IK;
4. feet, hands, elbows, trunk and head are kept on the floor, measured on the actual skinned mesh, and smoothed;
5. it writes joint data, the cloth-shape weights for each frame, and optionally a GLB animation.

Results (30 fps, printed by the script each run):

| Clip | Frames | Lowest point below floor | Highest the lowest point ever is | Planted-foot speed L / R |
|---|---|---|---|---|
| `140_08` get up from back | 225 | 12.8 mm | 14.9 mm | 0.036 / 0.028 m/s |
| `139_02` idle, shifting weight | 235 | 1.4 mm | 1.3 mm | 0.025 / 0.022 m/s |
| `137_28` waiting | 931 | 6.5 mm | 2.9 mm | 0.026 / 0.022 m/s |
| `140_06` "idle" (wary crouch) | 891 | 4.2 mm | 4.3 mm | 0.015 / 0.017 m/s |

Sheets: `research/char_renders/retarget_getup.jpg`, `research/char_renders/retarget_idle.jpg` (6 frames each, real clothes shapes driven by the pose).
In Godot (`tools/char/godot/run_check.sh`) both clips play on the hero's own skeleton with every track finding its bone and joint positions
within 0.52 mm of the Python result at eight sampled frames.

What is not right yet: fingers hold one relaxed curl (no source data); the head-down prone get-up (`140_01`) leaves the pelvis a few
centimetres high; toes do not bend at push-off; hands are near the floor but not locked to it; only the CMU naming has been tested.

Retargeted test clips (skeleton-only GLB with the animation) are in `assets_src/characters/hero/test_clips/`.

## Rebuild

```
.venv/bin/python -I tools/char/fetch_mocap.py all
.venv/bin/python -I tools/char/mocap_index.py
blender -b --factory-startup --python-exit-code 1 -P tools/char/mocap_fbx_index.py -- research/mocap_index_rocketbox.tsv
.venv/bin/python -I tools/char/hero/retarget.py hero assets_src/characters/hero/hero.glb assets_src/mocap/cmu_bvh/140_08.bvh work/hero/clips/140_08.npz --fps 30 --glb assets_src/characters/hero/test_clips/getup_back_cmu140_08.glb
blender -b --factory-startup --python-exit-code 1 -P tools/char/hero/render_clip.py -- hero assets_src/characters/hero/hero.glb work/hero/clips/140_08.npz work/hero/final/getup --times 0,1.9,2.7,3.5,4.3,5.4 --rel --endheading --az 48
```
