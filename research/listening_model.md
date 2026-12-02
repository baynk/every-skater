# Listening model

Written by `tools/audio/listen_report.py` from `research/listening_model_results.json`. Every number below comes from that file or the manifest.

## How to call it

```
.venv/bin/python -I tools/audio/listen.py a.wav b.wav              # one line per file
.venv/bin/python -I tools/audio/listen.py --json out.json *.wav    # machine readable ("-" = stdout)
.venv/bin/python -I tools/audio/listen.py --describe a.wav         # adds a sentence from the audio LLM (see below: not trusted, weights deleted)
```
For each file: `p_real_skate`, `p_other`, `p_synth`, `p_game` (they add up to 1), a verdict, AudioSet tags, and a description made of the closest phrases and top tags. About 10 s to load, then well under a second per 5 s of sound when the GPU is free. Long files are heard in 5 s windows. Everything runs on this Mac with no network.

From Python: `from listen import listen; listen([paths])`.

## What it is

Three open models hear the sound: the Audio Spectrogram Transformer trained on AudioSet (it has a Skateboard class) and two CLAP encoders (unfused and larger general). A four-way linear classifier (real skating, other real sound, synthetic, video game) sits on their embeddings: `tools/audio/listen_probe.npz`.

## The test

410 clips of 5 s and 393 single events of 0.9 s. No label came from a listening model: they come from the recordists' own titles, from FSD50K's human annotators, from how the clip was made (synthetic), and for the tapes and games from me (the agent) looking at the picture without the sound:

| | 5 s | 0.9 s events | where from |
|---|---|---|---|
| real skating | 167 | 119 | the `raw-*` tapes in refs/clips (5 s windows where a rider is on screen), Freesound clips whose human-checked FSD50K label is Skateboard, named one-shots |
| other real sounds | 190 | 204 | FSD50K, human-checked: hammers, doors, bikes, trains, trolleys, dishes, footsteps, clatter, wind, plus the talking-only parts of the same tapes |
| synthetic | 31 | 48 | my own numpy imitations: filtered-noise rolls, clicks, grinds, screeches, in 12 families |
| skateboarding games | 22 | 22 | Skate 3, Skater XL, THPS 1-4 remakes, THPS 2, Thrasher, in windows where the tagger hears little music (Music below 0.22) and the picture shows play |

Blind: files have random hex names and a random order, and the scoring step is the only one that opens the labels. Every clip was low-passed at 14 kHz, put through one AAC round trip and set to the same peak, so that bandwidth, codec and level could not give the answer away. `listen.py` does the same to what it hears.

The single events were heard twice: with their surroundings (0.9 s) and alone (0.28 s, faded like a cut one-shot), because the library is made of the second kind.

The classifier is always scored on sources it was not trained on (10 folds, grouped by recordist, tape, game or synth family; its one setting chosen inside the training part). Prompts for the zero-shot rows were fixed before any result was seen. Intervals are 95 %, resampling whole sources.

## Result

Area under the ROC curve (1 = perfect, 0.5 = coin toss) for real skating against:

| Model | Clips | other real sounds | my synthetic imitations | game audio | all three | balanced accuracy |
|---|---|---|---|---|---|---|
| tagger: P(Skateboard) | 5 s | 0.978 [0.96, 0.99] | 0.990 [0.97, 1.00] | 0.728 [0.60, 0.91] | 0.957 [0.91, 0.98] |  |
| tagger: P(Skateboard) | 0.9 s | 0.915 [0.88, 0.95] | 0.938 [0.89, 0.97] | 0.795 [0.67, 0.94] | 0.909 [0.87, 0.95] |  |
| tagger: P(Skateboard) | 0.28 s, event alone | 0.820 [0.78, 0.87] | 0.807 [0.71, 0.90] | 0.737 [0.51, 0.88] | 0.811 [0.75, 0.86] |  |
| CLAP unfused, prompts | 5 s | 0.974 [0.95, 0.99] | 0.999 [1.00, 1.00] | 0.850 [0.74, 0.96] | 0.963 [0.94, 0.98] | 0.747 |
| CLAP unfused, prompts | 0.9 s | 0.959 [0.92, 0.98] | 0.991 [0.97, 1.00] | 0.930 [0.82, 0.99] | 0.959 [0.93, 0.98] | 0.853 |
| CLAP unfused, prompts | 0.28 s, event alone | 0.936 [0.88, 0.97] | 0.948 [0.89, 0.98] | 0.900 [0.76, 0.99] | 0.916 [0.87, 0.95] | 0.81 |
| CLAP general, prompts | 5 s | 0.991 [0.98, 1.00] | 1.000 [1.00, 1.00] | 0.808 [0.72, 0.97] | 0.978 [0.94, 1.00] | 0.8 |
| CLAP general, prompts | 0.9 s | 0.965 [0.94, 0.99] | 0.993 [0.97, 1.00] | 0.948 [0.91, 1.00] | 0.960 [0.93, 0.98] | 0.904 |
| CLAP general, prompts | 0.28 s, event alone | 0.935 [0.88, 0.97] | 0.979 [0.94, 0.99] | 0.909 [0.79, 0.99] | 0.922 [0.88, 0.96] | 0.827 |
| CLAP both, prompts | 5 s | 0.983 [0.97, 0.99] | 1.000 [1.00, 1.00] | 0.863 [0.78, 0.98] | 0.975 [0.95, 0.99] | 0.774 |
| CLAP both, prompts | 0.9 s | 0.967 [0.93, 0.99] | 0.996 [0.98, 1.00] | 0.955 [0.90, 0.99] | 0.969 [0.95, 0.99] | 0.902 |
| CLAP both, prompts | 0.28 s, event alone | 0.943 [0.89, 0.97] | 0.979 [0.95, 0.99] | 0.925 [0.80, 0.98] | 0.937 [0.90, 0.97] | 0.86 |
| probe (held-out sources) | 5 s | 0.991 [0.98, 1.00] | 1.000 [1.00, 1.00] | 0.914 [0.83, 1.00] | 0.981 [0.96, 1.00] | 0.948 |
| probe (held-out sources) | 0.9 s | 0.976 [0.94, 0.99] | 1.000 [1.00, 1.00] | 0.969 [0.94, 0.99] | 0.974 [0.95, 0.99] | 0.909 |
| probe (held-out sources) | 0.28 s, event alone | 0.950 [0.92, 0.97] | 0.998 [0.99, 1.00] | 0.903 [0.79, 0.98] | 0.949 [0.92, 0.97] | 0.878 |
| probe trained on isolated events too | 5 s | 0.990 [0.98, 1.00] | 1.000 [1.00, 1.00] | 0.873 [0.78, 1.00] | 0.975 [0.94, 0.99] | 0.939 |
| probe trained on isolated events too | 0.9 s | 0.976 [0.95, 0.99] | 1.000 [1.00, 1.00] | 0.957 [0.92, 0.99] | 0.974 [0.95, 0.99] | 0.917 |
| probe trained on isolated events too | 0.28 s, event alone | 0.953 [0.91, 0.98] | 1.000 [1.00, 1.00] | 0.893 [0.80, 0.98] | 0.949 [0.91, 0.97] | 0.876 |
| Qwen2.5-Omni-7B, question | 5 s | 0.819 [0.70, 0.89] | 0.971 [0.94, 0.99] | 0.846 [0.69, 0.98] | 0.873 [0.79, 0.93] | 0.741 |
| Qwen2.5-Omni-7B, question | 0.9 s | 0.387 [0.27, 0.53] | 0.949 [0.85, 0.99] | not enough | 0.826 [0.71, 0.90] | 0.597 |

The classifier calls 95% of 5 s skating clips skating and 95% of the rest not skating; for single events 87% and 95%; for events alone 84% and 92%.

Confusion, held-out sources (rows: truth; columns: answer):

5 s

| | real skating | other real | synthetic | game |
|---|---|---|---|---|
| real skating | 158 | 7 | 0 | 2 |
| other real | 4 | 183 | 2 | 1 |
| synthetic | 0 | 3 | 28 | 0 |
| game | 8 | 0 | 0 | 14 |

0.9 s events

| | real skating | other real | synthetic | game |
|---|---|---|---|---|
| real skating | 103 | 14 | 0 | 2 |
| other real | 9 | 188 | 3 | 4 |
| synthetic | 0 | 5 | 43 | 0 |
| game | 4 | 6 | 0 | 12 |

0.28 s, events alone

| | real skating | other real | synthetic | game |
|---|---|---|---|---|
| real skating | 100 | 9 | 2 | 8 |
| other real | 16 | 143 | 31 | 14 |
| synthetic | 0 | 2 | 46 | 0 |
| game | 7 | 9 | 1 | 5 |

## What to trust, and what not

- **It tells skating from other real sounds**, and from crude synthesis, on recordings it has never heard.
- **Game audio is the weak spot.** 19 of 66 game clips (the same moments heard at 3 lengths) were called real skating, 14 of them from Skate 3, whose effects are themselves recordings of real boards. Only six game videos were available, so the interval is wide. A pass against game audio means little more than "not obviously a game".
- **"Synthetic" here means my own imitations.** Good foley or a good sample-based synth was not tested. An AUC of 1.00 says it rejects filtered noise and clicks, no more.
- **It cannot say whether a mix is realistic.** A game that plays real recordings in the wrong places will still score as real skating.
- **A single impact cut out of its surroundings is the hardest case**: AUC 0.95 against other real sounds and 84% of skating events recognised, against 0.98 and 87% with 0.9 s around them. A tail pop cut to 0.1 s is shorter still. So for the library the score of the recording around a cut counts for more than the score of the cut alone (both are in the manifest).
- **Not for ambience.** 3 of the 25 real ambience beds (river_01, river_02, wind_trees_02) come out as "synthetic": steady water and wind look like filtered noise to it.
- One of the recordings labelled real skating (`fs_746602`, one of 167 long clips and one of 119 events) was later kept out of the library because its author does not say how the sounds were made. It stays in the test as it was labelled beforehand.
- CLAP unfused was trained on LAION-630k, which includes Freesound sounds up to about id 632,000, so it may have seen some of the Freesound positives. The `raw-*` tapes cannot be in it: with only those as positives (87 clips) against 167 other real 5 s clips from elsewhere, the AUC is 0.997 for the classifier and 0.976 for the two CLAPs alone.

## The audio LLM (Qwen2.5-Omni-7B, 4 bit, llama.cpp) was tried and lost

It runs on this Mac (about 6 GB, 5 to 10 s a clip with the machine busy). Asked the same four-way question blind on 145 of the 5 s clips and 115 of the events, it reached AUC 0.82 against other real sounds on 5 s clips and 0.39 on single events, which is no better than guessing: it calls most single impacts computer-generated. It is not used for any verdict, and its weights (5.8 GB, Qwen Research Licence) were deleted to keep the folder under its limit. `tools/audio/get_models.py omni` fetches them again for `--describe`.

Free descriptions (blind): how often it mentioned a skateboard.

| Truth | Clips | Mentions a skateboard |
|---|---|---|
| real long | 8 | 4 |
| real short | 8 | 0 |
| other long | 8 | 0 |
| other short | 8 | 0 |
| synth long | 8 | 0 |
| synth short | 8 | 0 |
| game long | 8 | 0 |
| game short | 8 | 0 |

So a description from it is a hint at best.

## The library, scored

`p` is the cut alone, `p in context` the 0.9 s (one-shots) or 5 s (loops) of the original recording around it. For recordists who also appear in the test set the classifier was refitted without them first.

| Category | Files | mean p | mean p in context | files with p in context below 0.5 |
|---|---|---|---|---|
| pop_concrete | 9 | 0.24 | 0.96 | 0 |
| pop_wood | 1 | 0.71 | 0.97 | 0 |
| flick | 3 | 0.10 | 0.99 | 0 |
| flick_rub (not skating) | 8 | 0.03 | 0.45 | 5 |
| catch | 4 | 0.03 | 0.80 | 1 |
| land_light | 9 | 0.54 | 0.87 | 0 |
| land_heavy | 10 | 0.83 | 0.81 | 2 |
| land_wood | 6 | 0.59 | 0.80 | 1 |
| land_sketchy | 5 | 0.89 | 0.96 | 0 |
| push | 5 | 0.77 | 0.85 | 0 |
| push_shoe (not skating) | 8 | 0.49 | 0.05 | 8 |
| powerslide | 6 | 0.95 | 0.96 | 0 |
| grind_metal | 11 | 0.77 | 0.71 | 3 |
| grind_concrete | 5 | 0.78 | 0.96 | 0 |
| grind_coping | 3 | 0.86 | 0.99 | 0 |
| slide_metal | 5 | 0.79 | 0.95 | 0 |
| slide_ledge | 7 | 0.56 | 0.90 | 0 |
| lock_metal | 11 | 0.46 | 0.35 | 7 |
| lock_concrete | 4 | 0.58 | 0.99 | 0 |
| scrape | 5 | 0.78 | 0.84 | 1 |
| crack | 12 | 0.88 | 0.99 | 0 |
| crack_wood | 10 | 0.63 | 0.98 | 0 |
| kerb_bump | 4 | 0.93 | 0.97 | 0 |
| coping_clack | 11 | 0.92 | 0.97 | 0 |
| roll_up | 7 | 0.99 | 0.99 | 0 |
| board_tumble | 12 | 0.96 | 0.98 | 0 |
| board_shoot | 5 | 0.98 | 0.98 | 0 |
| board_hit_wall | 7 | 0.74 | 0.75 | 0 |
| kick_up | 5 | 0.90 | 0.70 | 1 |
| set_down | 10 | 0.92 | 0.75 | 2 |
| board_tap | 11 | 0.51 | 0.44 | 7 |
| bail | 3 | 0.99 | 1.00 | 0 |
| body_fall (not skating) | 8 | 0.02 | 0.01 | 8 |
| cheer (not skating) | 10 | 0.03 | 0.02 | 10 |
| ohh (not skating) | 9 | 0.00 | 0.00 | 9 |
| roll_smooth | 4 | 0.94 | 0.90 | 0 |
| roll_rough | 6 | 0.87 | 0.86 | 1 |
| roll_brick | 3 | 0.97 | 0.99 | 0 |
| roll_slabs | 2 | 0.99 | 1.00 | 0 |
| roll_wood | 4 | 0.99 | 0.97 | 0 |
| roll_metal (1 of 2 not skating) | 2 | 0.43 | 0.48 | 1 |
| murmur (not skating) | 3 | 0.00 | 0.01 | 3 |
| river (not skating) | 3 | 0.01 | 0.01 | 3 |
| city_hum (not skating) | 2 | 0.17 | 0.18 | 2 |
| autumn_birds (not skating) | 3 | 0.01 | 0.01 | 3 |
| wind_trees (not skating) | 2 | 0.10 | 0.05 | 2 |
| train_viaduct (not skating) | 5 | 0.03 | 0.06 | 5 |
| hall_tone (not skating) | 2 | 0.02 | 0.02 | 2 |
| viaduct (not skating) | 1 | 0.04 | 0.06 | 1 |
| skatepark_hall | 1 | 0.32 | 0.11 | 1 |
| drips (not skating) | 3 | 0.00 | 0.00 | 3 |
| gulls (not skating) | 3 | 0.00 | 0.00 | 3 |

Skating files that stay below 0.5 both ways (22): kept only where the recordist's own title names skateboarding and the spectrogram shows the event; each is listed here so that a person can overrule it.

- catch_02.wav: p 0.02, in context 0.45, sounds like "static"; `fs_515230` "skateboard kickflip by nolimitkid"
- land_heavy_09.wav: p 0.41, in context 0.28, sounds like "a gunshot"; `fs_568405` "Skateboard Ollie Interior 1 (2) by Sheyvan"; indoors, room sound
- land_wood_04.wav: p 0.17, in context 0.47, sounds like "a skateboard landing on a wooden ramp"; `fs_196702` "Skateboard Drive And Wooden Ramp.wav by tjandrasounds"; skate hall, long reverb
- grind_metal_01.wav: p 0.27, in context 0.07, sounds like "skateboard wheels rolling over metal"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- grind_metal_02.wav: p 0.13, in context 0.03, sounds like "skateboard trucks grinding on a metal rail"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- grind_metal_03.wav: p 0.36, in context 0.12, sounds like "a skateboard sliding along a ledge"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- lock_metal_01.wav: p 0.43, in context 0.05, sounds like "hammering"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- lock_metal_02.wav: p 0.21, in context 0.09, sounds like "hammering"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- lock_metal_03.wav: p 0.32, in context 0.03, sounds like "hammering"; `fs_655371` "skateboard grinding on metal rail.wav by 21100495"
- lock_metal_07.wav: p 0.39, in context 0.09, sounds like "hammering"; `fs_243766` "Skateboard hitting metal rail.wav by Bruno_Garcez"
- lock_metal_08.wav: p 0.21, in context 0.07, sounds like "hammering"; `fs_243766` "Skateboard hitting metal rail.wav by Bruno_Garcez"
- lock_metal_10.wav: p 0.27, in context 0.08, sounds like "hammering"; `fs_243766` "Skateboard hitting metal rail.wav by Bruno_Garcez"
- lock_metal_11.wav: p 0.19, in context 0.09, sounds like "hammering"; `fs_243766` "Skateboard hitting metal rail.wav by Bruno_Garcez"
- board_tap_01.wav: p 0.17, in context 0.27, sounds like "a drum"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_02.wav: p 0.12, in context 0.07, sounds like "a wooden box being hit"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_03.wav: p 0.38, in context 0.04, sounds like "a wooden box being hit"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_04.wav: p 0.27, in context 0.13, sounds like "a wooden box being hit"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_05.wav: p 0.40, in context 0.05, sounds like "a wooden box being hit"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_06.wav: p 0.27, in context 0.10, sounds like "a wooden box being hit"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- board_tap_07.wav: p 0.05, in context 0.24, sounds like "a drum"; `fs_515233` "skateboards props by nolimitkid"; recordist: skateboarding way of giving props to one another
- roll_rough_05.wav: p 0.44, in context 0.47, sounds like "skateboard wheels rolling on smooth concrete"; `wc_Cruiser_Board_Santaharjuntie_38_Tampere_in_April_27_2018` "File:Cruiser Board, Santaharjuntie 38, Tampere, in April 27, 2018.webm"; cruiser board, wide soft wheels
- skatepark_hall_01.ogg: p 0.32, in context 0.11, sounds like "hammering"; `wc_Algemene_sfeer_in_Skatepark_Amsterdam_NDSM_werf_SoundCloud_G` "File:Algemene sfeer in Skatepark Amsterdam NDSM-werf - SoundCloud - GvNL-Steim Workshop.ogg"; skaters riding in a ship-yard hall

## Rerun

```
.venv/bin/python -I tools/audio/get_models.py clap larger ast       # weights, 1.7 GB, ungated
.venv/bin/python -I tools/audio/fetch_testneg.py                    # non-skating test sounds
.venv/bin/python -I tools/audio/synth_imitations.py                 # synthetic imitations
.venv/bin/python -I tools/audio/testset.py                          # blind files + truth.json
.venv/bin/python -I tools/audio/validate_listen.py embed
.venv/bin/python -I tools/audio/validate_listen.py embed_tiny
.venv/bin/python -I tools/audio/validate_listen.py omni 260         # optional, needs get_models.py omni
.venv/bin/python -I tools/audio/validate_listen.py describe 12      # optional
.venv/bin/python -I tools/audio/validate_listen.py score
.venv/bin/python -I tools/audio/listen_report.py
.venv/bin/python -m pytest -q tools/audio/tests/test_listen.py
```

