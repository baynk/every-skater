# Sources

Everything in the game that somebody else made, and everything that is our own, file by file.

Written by `tools/build/sources.py` from the desks' records; do not edit by hand. `tools/build/test_sources.py` reads the records again and fails when a shipped file is missing here, when a row says something else than its record, or when anything may not ship. File names are relative to `game/`; `app:` is the built app.

## At a glance

1205 files ship. 1 scenes, 87 scripts, 70 shaders were written here and need no row of their own (what is borrowed in them has one, under Engine and libraries). Of the other 1047, 977 have something borrowed in them and 70 are wholly our own.

| Licence of what is borrowed | Things | Files it is in | What it asks |
|---|---|---|---|
| [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 142 | 427 | nothing |
| [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | 48 | 460 | credit, a link to the licence, and to say what was changed |
| [Public Domain Mark 1.0](https://creativecommons.org/publicdomain/mark/1.0/) | 25 | 74 | nothing (the mark is its uploader's word that no rights are left) |
| [MIT](https://opensource.org/license/mit) | 10 | 14 | its notice, with the program |
| [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 9 | 4 | credit, a link to the licence, and to say what was changed |
| [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/) | 6 | 5 | credit, a link to the licence, and to say what was changed; what is made from it stays under this licence |
| [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) | 4 | 2 | credit, a link to the licence, and to say what was changed; what is made from it stays under this licence |
| [Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0) | 2 | the program | its text, with the program |
| [BSD 3-Clause](https://opensource.org/license/bsd-3-clause) | 1 | the program | its notice, with the program |
| [SIL OFL 1.1](https://openfontlicense.org) | 1 | 6 | its notice and its text with the font; the font is not sold by itself |
| [not free: the mark of Every](https://every.to) | 1 | 3 | to stay as it is, and to be nowhere but here |
| [CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/) | 1 | 1 | credit, a link to the licence, and to say what was changed; what is made from it stays under this licence |
| [Public domain (CC dedication)](https://creativecommons.org/licenses/publicdomain/) | 1 | 1 | nothing |
| [CMU mocap terms](https://mocap.cs.cmu.edu) | 1 | 2 | its sentence of thanks |

The logo of Every is not free (see Marks). Nothing else here is non-commercial, forbids changes, or is of unknown licence. A file made of several things is counted once for each licence.

## Share-alike

These ask that what is made from them stays under the same licence. The songs stay as they are, only coded again. A film with one of these songs under it counts as made from it, so it would have to be under the same licence (`research/music.md`): films of the game have to use other songs. What was tracked from these films, the clips named here, is offered under the licence of its film; the rest of the game is only kept beside it.

- “We All Fall Down” by Lorenzo's Music, CC BY-SA 3.0: the song
- “Run Run” by Yellow Cop, CC BY-SA 4.0: the song
- “Orbiting A Distant Planet” by Quantum Jazz, CC BY-SA 4.0: the song
- “One For Brownie” by The Good Lawdz, CC BY-SA 4.0: the song
- “2/3 Straight Edge” by Angstbreaker, CC BY-SA 4.0: the song
- “Ollie 2.ogv” by Medvedev, CC BY-SA 3.0: clip ollie_a in `anim/clips.json`
- “Kickflip.ogv” by Medvedev, CC BY-SA 3.0: clips kickflip, roll in `anim/clips.json`
- “Kenyan skateboarding.webm” by Drewperez1, CC BY-SA 4.0: clips push, manual, flip_manual, drop_land, crouch in `anim/clips.json`
- “Ollie 1.ogv” by Medvedev, CC BY-SA 3.0: clip ollie_b in `anim/clips.json`
- “A Game of SKATE” by Dan Callahan, CC BY-SA 2.5: clip tre in `anim/clips.json`
- “Day of the Town (2017-09-09) - Skateboarding - 0099.webm” by Zelio007, CC BY-SA 4.0: clip g_dt50 in `anim/clips.json`
- “Kaos o MoMa” by Salmo is taken under CC BY 4.0; the artist's other page has it under share-alike

## To settle

- “Kaos o MoMa” by Salmo: CC BY 4.0 on the page it was taken from, share-alike on the artist's other page: BY-SA 4.0 on Bandcamp. A CC licence given once is not withdrawn, so it ships under CC BY 4.0; whoever wants no doubt in a film of the game leaves it out.
- “2/3 Straight Edge” by Angstbreaker (check grade A). The BY-NC-SA link on the band's site belongs to its do-it-yourself merchandise artwork, not to the music (the page says the EP was released under CC BY-SA).
- “Write it Down” by Square People (check grade A). On FMA the same track is CC BY 3.0; on the artists' Bandcamp page it is CC BY 4.0.
- “My Always Mood” by Broke For Free (check grade A). Whether every sound was played or some were sampled is not stated.
- “The Days Go Slow” by Unheard Music Concepts (check grade A). The artists ask (beyond CC BY) that the track not be remixed into other music; plain use in a game or video is what they invite.
- 25 recordings ship on the word of whoever uploaded them (Public Domain Mark: a label, not a licence). 25 of them are field recordings of radio aporee, uploaded by the people named.
- Share-alike films: what was tracked from them is offered under the licence of the film (see Share-alike). Whether following a body in a film makes an adaptation of it at all is not settled in law; this is the careful reading.

## Engine and libraries

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Godot Engine 4.7.2” (with 101 parts by others, listed below) | Godot Engine contributors; Juan Linietsky; Ariel Manzur | MIT | https://godotengine.org/license | 2026-11-16 | not changed; the official export template | `app:Contents/MacOS/Every Skater`, `app:Contents/Info.plist`, `app:Contents/PkgInfo`, `app:Contents/Resources/PrivacyInfo.xcprivacy` |
| “MoltenVK” (draws through Metal) | The Brenwill Workshop Ltd. | Apache 2.0 | https://github.com/KhronosGroup/MoltenVK | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “cereal” (part of MoltenVK) | Randolph Voorhies; Shane Grant | BSD 3-Clause | https://github.com/USCiLab/cereal | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “SPIRV-Tools” (part of MoltenVK) | The Khronos Group | Apache 2.0 | https://github.com/KhronosGroup/SPIRV-Tools | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “objc2, objc2-foundation, objc2-app-kit, objc2-encode” (part of AccessKit) | Steven Sheldon; Mads Marquart | MIT | https://github.com/madsmtm/objc2 | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “hashbrown” (part of AccessKit) | Amanieu d'Antras | MIT | https://github.com/rust-lang/hashbrown | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “uuid” (part of AccessKit) | The Rust Project Developers; Ashley Mannix; Christopher Armstrong; Dylan DPC; Hunar Roop Kahlon | MIT | https://github.com/uuid-rs/uuid | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “Rust standard library” (part of AccessKit) | The Rust Project Contributors | MIT | https://github.com/rust-lang/rust | 2026-11-16 | not changed; built into the engine's program | `app:Contents/MacOS/Every Skater` |
| “Hash without Sine” (pseudo-random numbers in a shader) | David Hoskins | MIT | https://www.shadertoy.com/view/4djSRW | 2026-11-29 | written out again in our shaders, in some under other names and with other numbers of results | `art/shaders/bulb.gdshader`, `art/shaders/dam.gdshader`, `art/shaders/dust.gdshader`, `art/shaders/paint.gdshader`, `art/shaders/pigeon.gdshader`, `art/shaders/splash.gdshader`, `art/shaders/world.gdshaderinc` |
| “FidelityFX CAS” (contrast-adaptive sharpening) | Advanced Micro Devices, Inc. | MIT | https://github.com/GPUOpen-Effects/FidelityFX-CAS | 2026-11-29 | written out again in our shader, plain, with one weight, and our own light after it | `art/shaders/sharp.gdshader` |

Parts by others inside the engine, as the engine lists them (`tools/build/licences.gd`); their notices are in `game/LICENSES.txt`:

| Part | Copyright | Terms |
|---|---|---|
| Bullet Continuous Collision Detection and Physics Library | 2011, Ole Kniemeyer, MAXON, www.maxon.net; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur; 2003-2008, Erwin Coumans; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur; 2007, Starbreeze Studios; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur | Expat and Zlib |
| Linux AppStream Metadata File | 2017-2022, Rémi Verschelde | CC0-1.0 |
| Godot Engine logo | 2017, Andrea Calabró | CC-BY-4.0 |
| Betsy | 2020-2022, Matias N. Goldberg | Expat |
| Chipmunk2D Joint Constraints | 2007, Scott Lembcke | Expat |
| Open Dynamics Engine | 2001-2003, Russell L. Smith, Alen Ladavac, Nguyen Binh | BSD-3-clause |
| Jolt Physics | 2021, Jorrit Rouwe; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur; 2021, Jorrit Rouwe | Expat |
| Joint Non-Local Means (JNLM) denoiser | 2020, Manuel Prandini; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur | Expat |
| The Android Open Source Project | 2008-2016, The Android Open Source Project; 2002, Google, Inc. | Apache-2.0 |
| ProcessPhoenix | 2015, Jake Wharton | Apache-2.0 |
| Robert Penner's Easing Functions | 2001, Robert Penner; 2014-present, Godot Engine contributors; 2007-2014, Juan Linietsky, Ariel Manzur | Expat |
| NVidia's FXAA 3.11, simplified by Simon Rodriguez | 2014-2015, NVIDIA CORPORATION; 2017 Simon Rodriguez | BSD-3-clause and Expat |
| Intel ASSAO and related files | 2016, Intel Corporation | Expat |
| Temporal Anti-Aliasing resolve implementation | 2016, Panos Karabelas | Expat |
| Subpixel Morphological Antialiasing | 2013, Jorge Jimenez; 2013, Jose I. Echevarria; 2013, Belen Masia; 2013, Fernando Navarro; 2013, Diego Gutierrez | Expat |
| AccessKit | 2023, The AccessKit Authors. | Expat |
| AMD FidelityFX Super Resolution | 2021, Advanced Micro Devices, Inc. | Expat |
| AMD FidelityFX Super Resolution 2 | 2022-2023, Advanced Micro Devices, Inc. | Expat |
| ANGLE | 2018, The ANGLE Project Authors. | BSD-3-clause |
| Arm ASTC Encoder | 2011-2025, Arm Limited | Apache-2.0 |
| Basis Universal | 2019-2025, Binomial LLC. | Apache-2.0 |
| Brotli | 2009, 2010, 2013-2016 by the Brotli Authors. | Expat |
| CA certificates | Mozilla Contributors | MPL-2.0 |
| Clipper2 | 2010-2025, Angus Johnson | BSL-1.0 |
| Convection Texture Tools Stand-Alone Kernels | 2018, Eric Lasota; 2018, Microsoft Corp. | Expat |
| D3D12 Memory Allocator | 2019-2022 Advanced Micro Devices, Inc. | Expat |
| DirectX Headers | Microsoft Corporation | Expat |
| doctest | 2016-2023, Viktor Kirilov | Expat |
| dr_libs | 2020, David Reid | Unlicense or MIT-0 |
| Embree | 2009-2021 Intel Corporation | Apache-2.0 |
| ENet | 2002-2024, Lee Salzman | Expat |
| etcpak | 2013-2022, Bartosz Taudul | BSD-3-clause |
| DroidSans font | 2008, The Android Open Source Project | Apache-2.0 |
| Inter font | 2016, The Inter Project Authors | OFL-1.1 |
| JetBrains Mono font | 2020, JetBrains s.r.o. | OFL-1.1 |
| Noto Sans font | 2012, Google Inc. | OFL-1.1 |
| Open Sans font | 2020, The Open Sans Project Authors | OFL-1.1 |
| Vazirmatn font | 2015, The Vazirmatn Project Authors. | OFL-1.1 |
| The FreeType Project | 1996-2025, David Turner, Robert Wilhelm, and Werner Lemberg. | FTL |
| GamepadMotionHelpers | 2020-2023, Julian "Jibb" Smart | Expat |
| glad | 2013-2022, David Herberth; 2013-2020, The Khronos Group Inc. | CC0-1.0 and Apache-2.0 |
| glslang | 2015-2020, Google, Inc.; 2014-2020, The Khronos Group Inc; 2002, NVIDIA Corporation. | glslang |
| Graphite engine | 2010, SIL International | Expat |
| Grisu2 float serialization algorithm | 2009, Florian Loitsch; 2018-2023, The simdjson authors | Expat and Apache-2.0 |
| HarfBuzz text shaping library | 2010-2022, Google, Inc.; 2015-2020, Ebrahim Byagowi; 2019,2020, Facebook, Inc.; 2012, 2015, Mozilla Foundation; 2011, Codethink Limited; 2008, 2010, Nokia Corporation and/or its subsidiary(-ies); 2009, Keith Stribley; 2011, Martin Hosken and SIL International; 2007, Chris Wilson; 2005-2006, 2020-2023, Behdad Esfahbod; 2004, 2007-2010, 2013, 2021-2023, Red Hat, Inc.; 1998-2005, David Turner and Werner Lemberg; 2016, Igalia, S.L.; 2022, Matthias Clasen; 2018, 2021, Khaled Hosny; 2018-2020, Adobe, Inc.; 2013-2015, Alexei Podtelezhnikov | HarfBuzz |
| International Components for Unicode | 2016-2024, Unicode, Inc. | Unicode |
| libbacktrace | 2012-2021, Free Software Foundation, Inc. | BSD-3-clause |
| libjpeg-turbo | 2009-2025, D. R. Commander; 2015, Viktor Szathmáry.; 1991-2020, Thomas G. Lane, Guido Vollbeding | BSD-3-clause and IJG |
| KTX | 2013-2020, Mark Callow; 2010-2020 The Khronos Group, Inc. | Apache-2.0 |
| OggVorbis | 2002, Xiph.org Foundation; 2002-2015, Xiph.org Foundation | BSD-3-clause |
| libpng | 1995-2026, The PNG Reference Library Authors.; 2018-2026, Cosmin Truta.; 2000-2002, 2004, 2006-2018 Glenn Randers-Pehrson.; 1996-1997, Andreas Dilger.; 1995-1996, Guy Eric Schalnat, Group 42, Inc. | Zlib |
| OggTheora | 2002-2009, Xiph.org Foundation | BSD-3-clause |
| WebP codec | 2010, Google Inc. | BSD-3-clause |
| Manifold | 2020-2025, The Manifold Authors | Apache-2.0 |
| Mbed TLS | The Mbed TLS Contributors | Apache-2.0 |
| meshoptimizer | 2016-2026, Arseny Kapoulkine | Expat |
| metal-cpp | 2024, Apple Inc. | Apache-2.0 |
| mingw-std-threads | 2016, Mega Limited | BSD-2-clause |
| MiniUPnP Project | 2005-2025, Thomas Bernard | BSD-3-clause |
| MiniZip | 1998-2026, Gilles Vollant; 2007-2008, Even Rouault; 2009-2010, Mathias Svensson | Zlib |
| bcdec | 2022, Sergii Kudlai | Expat |
| Fast Filtering of Reflection Probes | 2016, Activision Publishing, Inc. | Expat |
| FastLZ | 2005-2020, Ariya Hidayat | Expat |
| FastNoise Lite | 2023, Jordan Peck and contributors | Expat |
| libjingle | 2012-2013, Google Inc. | BSD-3-clause |
| Tangent Space Normal Maps implementation | 2011, Morten S. Mikkelsen | Zlib |
| NVIDIA NVAPI (minimal excerpt) | 2019-2022, NVIDIA Corporation | Expat |
| OK Lab color space | 2021, Björn Ottosson | Expat |
| Minimal PCG32 implementation | 2014, M.E. O'Neill | Apache-2.0 |
| PolyPartition / Triangulator | 2011-2021, Ivan Fratric and contributors | Expat |
| Quite OK Audio Format | 2023, Dominic Szablewski | Expat |
| r128 library | Alan Hickman | Unlicense |
| SMAZ | 2006-2009, Salvatore Sanfilippo | BSD-3-clause |
| SMOL-V | 2016-2024, Aras Pranckevicius | Unlicense or Expat |
| stb libraries | Sean Barrett | Unlicense or Expat |
| YUV2RGB | 2008-2011, Robin Watts | BSD-2-clause |
| Multi-channel signed distance field generator | 2014-2025, Viktor Chlumsky | Expat |
| OpenXR Loader | 2020-2025, The Khronos Group Inc. | Apache-2.0 |
| PCRE2 | 1997-2024, University of Cambridge; 2009-2024, Zoltan Herczeg | BSD-3-clause |
| Recast | 2009, Mikko Mononen | Zlib |
| RVO2 | 2016, University of North Carolina at Chapel Hill | Apache-2.0 |
| SDL | 1997-2025, Sam Lantinga | Zlib |
| hidapi | 2010, Alan Ott, Signal 11 Software | BSD-3-clause |
| SPIRV-Cross | 2015-2021, Arm Limited | Apache-2.0 or Expat |
| SPIRV-Headers | 2015-2024, The Khronos Group Inc. | Expat |
| SPIRV-Reflect | 2017-2022, Google Inc. | Apache-2.0 |
| Swappy | 2019, The Android Open Source Project | Apache-2.0 |
| ThorVG | 2020-2026, The ThorVG Project | Expat |
| TinyEXR | 2014-2021, Syoyo Fujita; 2002, Industrial Light & Magic, a division of Lucas Digital Ltd. LLC | BSD-3-clause |
| ufbx | 2020, Samuli Raivio | Expat |
| V-HACD | 2011, Khaled Mamou; 2003-2009, Erwin Coumans | BSD-3-clause |
| volk | 2018-2025, Arseny Kapoulkine | Expat |
| Vulkan Headers | 2015-2025, The Khronos Group Inc.; 2015-2025, Valve Corporation; 2015-2025, LunarG, Inc. | Apache-2.0 |
| Vulkan Memory Allocator | 2017-2025, Advanced Micro Devices, Inc. | Expat |
| Wayland core protocol | 2008-2012, Kristian Høgsberg; 2010-2012, Intel Corporation; 2011, Benjamin Franzke; 2012, Collabora, Ltd. | Expat |
| Wayland protocols | 2008-2013, Kristian Høgsberg; 2010-2013, Intel Corporation; 2013, Rafael Antognolli; 2013, Jasper St. Pierre; 2014, Jonas Ådahl; 2014, Jason Ekstrand; 2014-2015, Collabora, Ltd.; 2015, Red Hat Inc. | Expat |
| Mesa Wayland protocols | 2008-2011, Kristian Høgsberg; 2010-2011, Intel Corporation | X11 |
| Wslay | 2011, 2012, 2015, Tatsuhiro Tsujikawa | Expat |
| xatlas | 2018-2020, Jonathan Young; 2013, Thekla, Inc; 2006, NVIDIA Corporation, Ignacio Castano | Expat |
| zlib | 1995-2026, Jean-loup Gailly and Mark Adler | Zlib |
| Zstandard | Meta Platforms, Inc. and affiliates. | BSD-3-clause |

## Type

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “DINish” (version 4.007, by Bert Driehuis and others) | The DINish Project Authors | SIL OFL 1.1 | https://github.com/playbeing/dinish | 2026-11-25 | not changed; set on the game's pages, drawn on its signs and on the tab of the beanie | `fonts/DINish-Medium.ttf`, `fonts/DINish-Regular.ttf`, `fonts/DINishCondensed-Bold.ttf`, `fonts/DINishCondensed-Medium.ttf`, `fonts/DINishCondensed-Regular.ttf`, `fonts/DINish-OFL.txt` |

## Marks

The logo belongs to Every. It is no free asset: it stands here because Ryan, who works for Every, has ordered it, and may not be taken from here. As it came: `design/every/` (two pictures and an SVG).

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Logo of Every” | Every | not free: the mark of Every (used by order of Ryan, who works for Every) | https://every.to | 2026-11-29 | not changed in its shape; turned into a picture for the engine (tools/ui/logo.gd); the first picture of a start (boot.png) has its letters before the script E is drawn | `icon/boot.png`, `src/ui/every.res`, `src/ui/every_stroke.res` |

## Sound effects

One row for each recording. Every file was cut, high-passed, faded or looped, and levelled; the exact span and the steps are in `game/audio/sfx_manifest.json`. Nothing comes from `refs/clips`, from a game or from a generator.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Skateboard_Kick_Flip.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105075/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_01.wav`, `audio/sfx/catch_01.wav`, `audio/sfx/land_light_01.wav` |
| “Skateboard_Ollie_Pop_Shove-It.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105076/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_02.wav`, `audio/sfx/flick_03.wav`, `audio/sfx/land_light_02.wav` |
| “Skateboard_Pop_Shove-It.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105077/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_03.wav`, `audio/sfx/land_light_03.wav` |
| “Skateboard_Faky_Heel_Flip.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105054/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_04.wav`, `audio/sfx/catch_05.wav`, `audio/sfx/catch_10.wav`, `audio/sfx/land_light_04.wav` |
| “Skateboard_180_Heel_Flip.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105050/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_05.wav`, `audio/sfx/flick_01.wav` |
| “Skateboard_Heel_Flip.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105073/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_06.wav`, `audio/sfx/flick_02.wav`, `audio/sfx/catch_04.wav`, `audio/sfx/land_light_05.wav` |
| “Skateboard_Geraeusch_I.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105055/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_07.wav`, `audio/sfx/land_light_07.wav` |
| “skateboard kickflip” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515230/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_08.wav`, `audio/sfx/catch_02.wav`, `audio/sfx/land_heavy_01.wav`, `audio/sfx/thump_01.wav` |
| “skateboarder_05.WAV” | Pixanaut | CC0 1.0 | https://freesound.org/people/Pixanaut/sounds/238976/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_concrete_09.wav`, `audio/sfx/catch_08.wav`, `audio/sfx/catch_09.wav`, `audio/sfx/land_heavy_02.wav`, `audio/sfx/thump_02.wav` |
| “Skateboard Jump.wav” | tjandrasounds | CC0 1.0 | https://freesound.org/people/tjandrasounds/sounds/196705/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/pop_wood_01.wav`, `audio/sfx/land_wood_05.wav` |
| “Skateboard Drive And Wooden Ramp.wav” | tjandrasounds | CC0 1.0 | https://freesound.org/people/tjandrasounds/sounds/196702/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/pop_wood_02.wav`, `audio/sfx/land_wood_01.wav`, `audio/sfx/land_wood_02.wav`, `audio/sfx/land_wood_03.wav`, `audio/sfx/land_wood_04.wav`, `audio/sfx/roll_wood_04.wav`, `audio/sfx/tick_95.wav`, `audio/sfx/tick_96.wav`, `audio/sfx/tick_97.wav`, `audio/sfx/tick_98.wav`, `audio/sfx/tick_99.wav`, `audio/sfx/tick_100.wav`, `audio/sfx/tick_101.wav` |
| “skateboard ollie” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515229/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/flick_04.wav`, `audio/sfx/catch_06.wav`, `audio/sfx/catch_07.wav` |
| “Skateboard_Pop_Shove-It_Revert.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105078/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/flick_05.wav`, `audio/sfx/flick_06.wav`, `audio/sfx/land_sketchy_02.wav` |
| “skateboard 360 flip” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515225/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/catch_03.wav` |
| “Skateboard_Inward_Heel_Flip.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105074/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_light_06.wav` |
| “Skateboard_Geraeusch_X.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105064/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_light_08.wav` |
| “Skateboard_Geraeusch_V.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105060/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_light_09.wav` |
| “BPS-SKATEBOARDING GRINDS-Slides-Concrete Ledge-Multiple Lands-1.wav” | bspiller5 | CC0 1.0 | https://freesound.org/people/bspiller5/sounds/478164/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_light_10.wav`, `audio/sfx/land_light_11.wav`, `audio/sfx/slide_ledge_01.wav`, `audio/sfx/slide_ledge_02.wav`, `audio/sfx/lock_concrete_01.wav`, `audio/sfx/lock_concrete_02.wav` |
| “Belle Vue Park, Lowestoft, UK - I Like It - It's Fun” | chase_lynn | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_33203_38175 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_light_12.wav`, `audio/sfx/grind_concrete_05.wav`, `audio/sfx/slide_ledge_06.wav` |
| “skateboarder_02.WAV” | Pixanaut | CC0 1.0 | https://freesound.org/people/Pixanaut/sounds/238973/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_03.wav`, `audio/sfx/thump_03.wav` |
| “Skate pass on road jump 1.wav” | Suso_Ramallo | CC BY 4.0 | https://freesound.org/people/Suso_Ramallo/sounds/119951/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_04.wav`, `audio/sfx/land_heavy_07.wav`, `audio/sfx/thump_04.wav`, `audio/sfx/thump_07.wav` |
| “Skate pass on road jump 2.wav” | Suso_Ramallo | CC BY 4.0 | https://freesound.org/people/Suso_Ramallo/sounds/119952/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_05.wav`, `audio/sfx/land_heavy_06.wav`, `audio/sfx/thump_05.wav`, `audio/sfx/thump_06.wav` |
| “Skateboard Ollie Interior 1 (3)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568404/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_08.wav`, `audio/sfx/thump_08.wav` |
| “Skateboard Ollie Interior 1 (2)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568405/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_09.wav`, `audio/sfx/thump_09.wav` |
| “Skateboard Ollie Interior 1 (1)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568406/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_heavy_10.wav`, `audio/sfx/thump_10.wav` |
| “Skateboard_Pop_Shove-It_Revert_II.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105079/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_sketchy_01.wav` |
| “Skateboard_Geraeusch_XIX.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105068/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_sketchy_03.wav` |
| “Skateboard_Geraeusch_XIV.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105067/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_sketchy_04.wav` |
| “Rose Walk, The Level, Brighton BN1 4ZN, Vereinigtes Königreich - Brighton - the Level - Skater Park” | Frank Schulte | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_56530_64659 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/land_sketchy_05.wav`, `audio/sfx/scrape_03.wav`, `audio/sfx/scrape_04.wav`, `audio/sfx/board_tumble_06.wav`, `audio/sfx/board_tumble_07.wav`, `audio/sfx/board_tumble_08.wav`, `audio/sfx/board_tumble_09.wav`, `audio/sfx/board_tumble_10.wav` |
| “Skateboard ride ollie then stop lift board.wav” | visionear | CC0 1.0 | https://freesound.org/people/visionear/sounds/540777/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/push_01.wav` |
| “Skate.wav” | BlackNeon1234 | CC0 1.0 | https://freesound.org/people/BlackNeon1234/sounds/348329/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/push_02.wav`, `audio/sfx/push_03.wav`, `audio/sfx/push_06.wav`, `audio/sfx/push_07.wav`, `audio/sfx/push_08.wav`, `audio/sfx/push_09.wav`, `audio/sfx/push_10.wav`, `audio/sfx/roll_smooth_02.wav`, `audio/sfx/tick_08.wav`, `audio/sfx/tick_09.wav`, `audio/sfx/tick_10.wav` |
| “skateboard.wav” | 21100354 | CC0 1.0 | https://freesound.org/people/21100354/sounds/595109/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/push_04.wav`, `audio/sfx/push_05.wav` |
| “Powerslide” | jarrondesnudo | CC0 1.0 | https://freesound.org/people/jarrondesnudo/sounds/581378/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_01.wav` |
| “powerslide (2).” | jarrondesnudo | CC0 1.0 | https://freesound.org/people/jarrondesnudo/sounds/581379/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_02.wav` |
| “powerslide 3” | jarrondesnudo | CC0 1.0 | https://freesound.org/people/jarrondesnudo/sounds/581380/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_03.wav` |
| “Marseille, Provence-Alpes-Côte d'Azur, France - Skatepark de la friche de la Belle de Mai” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_73187_85468 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_04.wav`, `audio/sfx/grind_concrete_06.wav` |
| “Southbank Skatepark.wav” | watkinsonic | CC0 1.0 | https://freesound.org/people/watkinsonic/sounds/533857/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_05.wav` |
| “Urban Skaters 01” | unfa | CC0 1.0 | https://freesound.org/people/unfa/sounds/200201/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/powerslide_06.wav` |
| “Urban Skaters 02” | unfa | CC0 1.0 | https://freesound.org/people/unfa/sounds/200200/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/powerslide_07.wav`, `audio/sfx/roll_brick_03.wav`, `audio/sfx/tick_53.wav`, `audio/sfx/tick_54.wav`, `audio/sfx/tick_55.wav`, `audio/sfx/tick_56.wav`, `audio/sfx/tick_57.wav`, `audio/sfx/tick_58.wav`, `audio/sfx/tick_59.wav` |
| “skateboard grinding on metal rail.wav” | 21100495 | CC0 1.0 | https://freesound.org/people/21100495/sounds/655371/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_metal_01.wav`, `audio/sfx/grind_metal_02.wav`, `audio/sfx/grind_metal_03.wav`, `audio/sfx/lock_metal_01.wav`, `audio/sfx/lock_metal_02.wav`, `audio/sfx/lock_metal_03.wav` |
| “Skateboard Metal Grinding.wav” | rokenjocu | CC0 1.0 | https://freesound.org/people/rokenjocu/sounds/262085/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_metal_04.wav` |
| “Skateboard Metal Grinding.1.wav” | rokenjocu | CC0 1.0 | https://freesound.org/people/rokenjocu/sounds/262079/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_metal_05.wav`, `audio/sfx/grind_metal_06.wav`, `audio/sfx/grind_metal_07.wav` |
| “Skateboard Metal Grinding.2.wav” | rokenjocu | CC0 1.0 | https://freesound.org/people/rokenjocu/sounds/262084/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_metal_08.wav`, `audio/sfx/grind_metal_09.wav`, `audio/sfx/grind_metal_10.wav`, `audio/sfx/grind_metal_11.wav` |
| “Museum of the Nation, 2300, East Javier Prado Avenue, San Juan Macías, San Borja, Lima, Province of Lima, Lima Metropolitan Area, Lima, 15041, Peru - Skateboarding in front of the Ministerio de Cultura” | Thijs Geritz | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_68766_79763 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_concrete_01.wav` |
| “3 Digue Gaston Berthe, 62100 Calais, France - Ambiance fin d'après-midi - skate Park” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_60113_69047 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_concrete_02.wav` |
| “Skatepark.wav” | SanChago | CC0 1.0 | https://freesound.org/people/SanChago/sounds/478147/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_concrete_03.wav` |
| “Carrer de Joaquín Costa, 40, 08001 Barcelona, Espagne - Barcelone - MACBA -skaters” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_57670_66007 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_concrete_04.wav`, `audio/sfx/bail_05.wav` |
| “Skateboard_Slide_I.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105082/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_concrete_07.wav` |
| “BPS-SKATEBOARDING GRINDS-Concrete Halfpipe-Truck Grinds.wav” | bspiller5 | CC0 1.0 | https://freesound.org/people/bspiller5/sounds/478166/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/grind_coping_01.wav`, `audio/sfx/grind_coping_02.wav`, `audio/sfx/grind_coping_03.wav`, `audio/sfx/lock_concrete_03.wav`, `audio/sfx/lock_concrete_04.wav`, `audio/sfx/lock_concrete_05.wav`, `audio/sfx/lock_concrete_06.wav`, `audio/sfx/lock_concrete_07.wav`, `audio/sfx/coping_clack_01.wav`, `audio/sfx/coping_clack_02.wav`, `audio/sfx/coping_clack_03.wav` |
| “Skateboard_Grinds.wav” | BlackNeon1234 | CC0 1.0 | https://freesound.org/people/BlackNeon1234/sounds/348326/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/slide_metal_01.wav`, `audio/sfx/slide_metal_02.wav`, `audio/sfx/slide_metal_03.wav`, `audio/sfx/slide_metal_04.wav`, `audio/sfx/slide_metal_05.wav`, `audio/sfx/lock_metal_04.wav`, `audio/sfx/lock_metal_05.wav`, `audio/sfx/lock_metal_06.wav` |
| “3 Digue Gaston Berthe, 62100 Calais, France - skatePark” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_60269_69222 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/slide_ledge_03.wav` |
| “Ambience_Almada_CitySkatePark_Daytime_Close_4824.wav” | pblzr | CC0 1.0 | https://freesound.org/people/pblzr/sounds/531811/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/slide_ledge_04.wav` |
| “Skate Board Park Zurich.wav” | Astounded | CC0 1.0 | https://freesound.org/people/Astounded/sounds/477450/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/slide_ledge_05.wav` |
| “Marseille, Provence-Alpes-Côte d'Azur, France - Skatepark de la friche de la Belle de Mai” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_73184_85458 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/slide_ledge_07.wav`, `audio/sfx/bail_04.wav` |
| “Skateboard hitting metal rail.wav” | Bruno_Garcez | CC0 1.0 | https://freesound.org/people/Bruno_Garcez/sounds/243766/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/lock_metal_07.wav`, `audio/sfx/lock_metal_08.wav`, `audio/sfx/lock_metal_09.wav`, `audio/sfx/lock_metal_10.wav`, `audio/sfx/lock_metal_11.wav` |
| “skateboard_ride.wav” | PHetish | CC0 1.0 | https://freesound.org/people/PHetish/sounds/398883/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/scrape_01.wav`, `audio/sfx/roll_brick_01.wav`, `audio/sfx/roll_brick_02.wav`, `audio/sfx/tick_39.wav`, `audio/sfx/tick_40.wav`, `audio/sfx/tick_41.wav`, `audio/sfx/tick_42.wav`, `audio/sfx/tick_43.wav`, `audio/sfx/tick_44.wav`, `audio/sfx/tick_45.wav`, `audio/sfx/tick_46.wav`, `audio/sfx/tick_47.wav`, `audio/sfx/tick_48.wav`, `audio/sfx/tick_49.wav`, `audio/sfx/tick_50.wav`, `audio/sfx/tick_51.wav`, `audio/sfx/tick_52.wav` |
| “skater at southbank.wav” | Noise Cuisine | CC BY 4.0 | https://freesound.org/people/Noise%20Cuisine/sounds/46880/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/scrape_02.wav`, `audio/sfx/bail_01.wav`, `audio/sfx/bail_02.wav`, `audio/sfx/bail_06.wav` |
| “Skateboard_Skate_schlittert.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105081/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/scrape_05.wav` |
| “BPS-SKATEBOARDING RIDING-City Street-Pushing-Fast-Long Strides-1.wav” | bspiller5 | CC0 1.0 | https://freesound.org/people/bspiller5/sounds/478165/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/crack_01.wav`, `audio/sfx/crack_02.wav`, `audio/sfx/crack_03.wav`, `audio/sfx/crack_04.wav`, `audio/sfx/crack_05.wav`, `audio/sfx/crack_one_01.wav`, `audio/sfx/crack_one_02.wav`, `audio/sfx/crack_one_03.wav`, `audio/sfx/crack_one_04.wav`, `audio/sfx/crack_one_05.wav`, `audio/sfx/crack_one_06.wav`, `audio/sfx/kerb_bump_05.wav`, `audio/sfx/kerb_bump_06.wav`, `audio/sfx/roll_rough_01.wav`, `audio/sfx/roll_rough_02.wav`, `audio/sfx/roll_rough_03.wav`, `audio/sfx/tick_11.wav`, `audio/sfx/tick_12.wav`, `audio/sfx/tick_13.wav`, `audio/sfx/tick_14.wav`, `audio/sfx/tick_15.wav`, `audio/sfx/tick_16.wav`, `audio/sfx/tick_17.wav`, `audio/sfx/tick_18.wav`, `audio/sfx/tick_19.wav`, `audio/sfx/tick_20.wav`, `audio/sfx/tick_21.wav`, `audio/sfx/tick_22.wav`, `audio/sfx/tick_23.wav`, `audio/sfx/tick_24.wav`, `audio/sfx/tick_25.wav`, `audio/sfx/tick_26.wav`, `audio/sfx/tick_27.wav`, `audio/sfx/tick_28.wav`, `audio/sfx/tick_29.wav`, `audio/sfx/tick_30.wav`, `audio/sfx/tick_31.wav` |
| “University of Colorado Boulder, 2055 Regent Drive, Boulder, CO 80302, USA - Skateboarding the Norlin Quad” | dudleyconnor24 | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_16676_19377 | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/crack_06.wav`, `audio/sfx/crack_07.wav`, `audio/sfx/crack_08.wav`, `audio/sfx/crack_09.wav`, `audio/sfx/crack_10.wav`, `audio/sfx/crack_11.wav`, `audio/sfx/crack_12.wav`, `audio/sfx/crack_one_07.wav`, `audio/sfx/crack_one_08.wav`, `audio/sfx/crack_one_09.wav`, `audio/sfx/crack_one_10.wav`, `audio/sfx/crack_one_11.wav`, `audio/sfx/crack_one_12.wav`, `audio/sfx/crack_one_13.wav`, `audio/sfx/crack_one_14.wav`, `audio/sfx/crack_one_15.wav`, `audio/sfx/crack_one_16.wav`, `audio/sfx/crack_one_17.wav`, `audio/sfx/crack_one_18.wav`, `audio/sfx/crack_one_19.wav`, `audio/sfx/crack_one_20.wav`, `audio/sfx/kerb_bump_04.wav`, `audio/sfx/roll_slabs_01.wav`, `audio/sfx/roll_slabs_02.wav`, `audio/sfx/tick_60.wav`, `audio/sfx/tick_61.wav`, `audio/sfx/tick_62.wav`, `audio/sfx/tick_63.wav`, `audio/sfx/tick_64.wav`, `audio/sfx/tick_65.wav`, `audio/sfx/tick_66.wav`, `audio/sfx/tick_67.wav`, `audio/sfx/tick_68.wav`, `audio/sfx/tick_69.wav`, `audio/sfx/tick_70.wav`, `audio/sfx/tick_71.wav`, `audio/sfx/tick_72.wav`, `audio/sfx/tick_73.wav` |
| “Skateboard rolling down wooden bridge.wav” | Bruno_Garcez | CC0 1.0 | https://freesound.org/people/Bruno_Garcez/sounds/243762/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/crack_wood_01.wav`, `audio/sfx/crack_wood_02.wav`, `audio/sfx/crack_wood_03.wav`, `audio/sfx/crack_wood_04.wav`, `audio/sfx/crack_wood_05.wav`, `audio/sfx/crack_wood_06.wav`, `audio/sfx/crack_wood_07.wav`, `audio/sfx/crack_wood_08.wav`, `audio/sfx/crack_wood_09.wav`, `audio/sfx/crack_wood_10.wav`, `audio/sfx/roll_wood_01.wav`, `audio/sfx/roll_wood_02.wav`, `audio/sfx/roll_wood_03.wav`, `audio/sfx/tick_74.wav`, `audio/sfx/tick_75.wav`, `audio/sfx/tick_76.wav`, `audio/sfx/tick_77.wav`, `audio/sfx/tick_78.wav`, `audio/sfx/tick_79.wav`, `audio/sfx/tick_80.wav`, `audio/sfx/tick_81.wav`, `audio/sfx/tick_82.wav`, `audio/sfx/tick_83.wav`, `audio/sfx/tick_84.wav`, `audio/sfx/tick_85.wav`, `audio/sfx/tick_86.wav`, `audio/sfx/tick_87.wav`, `audio/sfx/tick_88.wav`, `audio/sfx/tick_89.wav`, `audio/sfx/tick_90.wav`, `audio/sfx/tick_91.wav`, `audio/sfx/tick_92.wav`, `audio/sfx/tick_93.wav`, `audio/sfx/tick_94.wav` |
| “BPS-SKATEBOARDING RIDING-Concrete Skatepark-Transition-Cruising.wav” | bspiller5 | CC0 1.0 | https://freesound.org/people/bspiller5/sounds/478162/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/kerb_bump_01.wav`, `audio/sfx/kerb_bump_02.wav`, `audio/sfx/kerb_bump_03.wav` |
| “Skatepark-halfpipe” | jiserte | CC BY 4.0 | https://freesound.org/people/jiserte/sounds/189760/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/coping_clack_04.wav`, `audio/sfx/coping_clack_05.wav` |
| “Skate halfpipe” | jiserte | CC BY 4.0 | https://freesound.org/people/jiserte/sounds/189762/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/coping_clack_06.wav`, `audio/sfx/coping_clack_07.wav`, `audio/sfx/coping_clack_08.wav` |
| “Skateboarders at FDR Skate Park” | bertlewis | CC0 1.0 | https://freesound.org/people/bertlewis/sounds/630024/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/coping_clack_09.wav`, `audio/sfx/coping_clack_10.wav`, `audio/sfx/coping_clack_11.wav` |
| “Skateboard_Geraeusch_VII.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105062/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_01.wav` |
| “Skateboard_Geraeusch_XVIII.wav” | mbezzola | CC0 1.0 | https://freesound.org/people/mbezzola/sounds/105072/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_02.wav` |
| “Taking and Flipping Skateboard.wav” | tjandrasounds | CC0 1.0 | https://freesound.org/people/tjandrasounds/sounds/196703/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_03.wav`, `audio/sfx/board_tumble_04.wav`, `audio/sfx/set_down_10.wav` |
| “Skateboard Drop.1.wav” | rokenjocu | CC0 1.0 | https://freesound.org/people/rokenjocu/sounds/262081/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_05.wav`, `audio/sfx/set_down_04.wav` |
| “Park Spoor Noord, 2060 Antwerpen, België - Skatepark in Park Spoor Noord 1” | MaartenVanOverveldt | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_17274_20113 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_11.wav` |
| “Lisbon, Portugal - Skaters Lx” | Carlo Patrao | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_31912_36643 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tumble_12.wav` |
| “Impact - Skateboard 1 (1)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568428/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_01.wav` |
| “Impact - Skateboard 1 (2)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568429/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_02.wav` |
| “Impact - Skateboard 1 (3)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568430/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_03.wav` |
| “Impact - Skateboard 1 (4)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568431/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_04.wav` |
| “Impact - Skateboard 1 (5)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568432/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_05.wav` |
| “Impact - Skateboard 1 (6)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568433/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_06.wav` |
| “Impact - Skateboard 1 (7)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/568434/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_hit_wall_07.wav` |
| “dropping skateboard” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515227/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/set_down_01.wav` |
| “skateboard drop” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515231/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/set_down_02.wav` |
| “Skateboard Drop.wav” | rokenjocu | CC0 1.0 | https://freesound.org/people/rokenjocu/sounds/262078/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/set_down_03.wav` |
| “Skateboard, Handling.wav” | Bruno_Garcez | CC0 1.0 | https://freesound.org/people/Bruno_Garcez/sounds/243767/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/set_down_05.wav`, `audio/sfx/set_down_06.wav`, `audio/sfx/set_down_07.wav`, `audio/sfx/set_down_08.wav`, `audio/sfx/set_down_09.wav` |
| “skateboards props” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515233/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tap_01.wav`, `audio/sfx/board_tap_02.wav`, `audio/sfx/board_tap_03.wav`, `audio/sfx/board_tap_04.wav`, `audio/sfx/board_tap_05.wav`, `audio/sfx/board_tap_06.wav`, `audio/sfx/board_tap_07.wav` |
| “Betten.wav” | temawas | CC BY 4.0 | https://freesound.org/people/temawas/sounds/256811/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/board_tap_08.wav`, `audio/sfx/board_tap_09.wav`, `audio/sfx/board_tap_10.wav`, `audio/sfx/board_tap_11.wav` |
| “skateboard wheels spinning” | nolimitkid | CC0 1.0 | https://freesound.org/people/nolimitkid/sounds/515228/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/wheel_spin_01.wav` |
| “Skateboard Wheel 1 (1)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/567042/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/wheel_spin_02.wav`, `audio/sfx/wheel_spin_03.wav` |
| “Skateboard Wheel 1 (5)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/567045/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/wheel_spin_04.wav` |
| “Skateboard Wheel 1 (6)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/567044/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/wheel_spin_05.wav` |
| “Skateboard Wheel 1 (2)” | Sheyvan | CC0 1.0 | https://freesound.org/people/Sheyvan/sounds/567041/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/wheel_spin_06.wav` |
| “Marseille, Provence-Alpes-Côte d'Azur, France - Skatepark de la friche de la Belle de Mai” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_73188_85469 | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/bail_03.wav` |
| “Group of people - Screaming Yeaaaah - Outside - 04.wav” | Sirderf | CC BY 4.0 | https://freesound.org/people/Sirderf/sounds/332314/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/cheer_01.wav` |
| “Group of people - Screaming Yeaaaah - Outside - 02.wav” | Sirderf | CC BY 4.0 | https://freesound.org/people/Sirderf/sounds/332316/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/cheer_02.wav` |
| “Group of people - Screaming Yeaaaah - Outside - 06.wav” | Sirderf | CC BY 4.0 | https://freesound.org/people/Sirderf/sounds/332318/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/cheer_03.wav` |
| “Group of people - Screaming Yeaaaah - Outside - 05.wav” | Sirderf | CC BY 4.0 | https://freesound.org/people/Sirderf/sounds/332319/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/cheer_04.wav` |
| “Crowd Oooh.wav” | deleted_user_2104797 | CC0 1.0 | https://freesound.org/people/deleted_user_2104797/sounds/324890/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/ohh_01.wav`, `audio/sfx/ohh_02.wav`, `audio/sfx/ohh_03.wav` |
| “Small crowd reactions” | IENBA | CC0 1.0 | https://freesound.org/people/IENBA/sounds/488472/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/ohh_04.wav`, `audio/sfx/ohh_05.wav` |
| “kids_WOAH.wav” | DesignDean | CC0 1.0 | https://freesound.org/people/DesignDean/sounds/397317/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/ohh_06.wav`, `audio/sfx/ohh_07.wav` |
| “Grupo Ehhh Vitoreos” | sonidistapo | CC BY 4.0 | https://freesound.org/people/sonidistapo/sounds/395383/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/ohh_08.wav` |
| “gasps small crowd.wav” | dreamstobecome | CC0 1.0 | https://freesound.org/people/dreamstobecome/sounds/439258/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/ohh_09.wav` |
| “Skateboarding.wav” | joelcarrsound | CC0 1.0 | https://freesound.org/people/joelcarrsound/sounds/521835/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/roll_smooth_01.wav`, `audio/sfx/tick_01.wav`, `audio/sfx/tick_02.wav`, `audio/sfx/tick_03.wav`, `audio/sfx/tick_04.wav`, `audio/sfx/tick_05.wav`, `audio/sfx/tick_06.wav`, `audio/sfx/tick_07.wav` |
| “Andrew_Santiago_05_Longboard_..wav” | ars4063 | CC BY 4.0 | https://freesound.org/people/ars4063/sounds/620076/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/roll_rough_04.wav`, `audio/sfx/tick_32.wav`, `audio/sfx/tick_33.wav`, `audio/sfx/tick_34.wav`, `audio/sfx/tick_35.wav`, `audio/sfx/tick_36.wav`, `audio/sfx/tick_37.wav`, `audio/sfx/tick_38.wav` |
| “Skating_on_metalic_bridge.wav” | cornodrig | CC BY 4.0 | https://freesound.org/people/cornodrig/sounds/76135/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/sfx/roll_metal_01.wav` |
| “skate.wav” | ggc9 | CC0 1.0 | https://freesound.org/people/ggc9/sounds/238522/ | 2026-11-25 | cut, high-passed, faded, looped, levelled | `audio/sfx/roll_metal_02.wav`, `audio/sfx/tick_102.wav`, `audio/sfx/tick_103.wav`, `audio/sfx/tick_104.wav`, `audio/sfx/tick_105.wav`, `audio/sfx/tick_106.wav`, `audio/sfx/tick_107.wav`, `audio/sfx/tick_108.wav` |
| “Outdoor crowd noise” | Awesoman | CC0 1.0 | https://freesound.org/people/Awesoman/sounds/129344/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/sfx/murmur_01.wav` |
| “WALLAEXT.aiff” | thorvandahl | CC BY 4.0 | https://freesound.org/people/thorvandahl/sounds/383313/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/sfx/murmur_02.wav` |
| “Indoor adult murmur, small group.wav” | SpliceSound | CC0 1.0 | https://freesound.org/people/SpliceSound/sounds/260121/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/sfx/murmur_03.wav` |
| “WaterVariations-016.wav” | kretopi | CC0 1.0 | https://freesound.org/people/kretopi/sounds/406773/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/splash_01.wav` |
| “Water splash & drops 1” | giddster | CC0 1.0 | https://freesound.org/people/giddster/sounds/386437/ | 2026-11-25 | cut, high-passed, faded, levelled | `audio/sfx/splash_02.wav`, `audio/sfx/splash_03.wav` |

## Rooms

Impulse responses that were recorded in real places. What ships is what those places give back of the recordings above (`game/audio/room_manifest.json` says for every file of which; `tools/audio/rooms.py`).

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “R1 Nuclear Reactor Hall (impulse responses)” | www.openairlib.net, Audiolab, University of York, Dr. Damian T. Murphy | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=626 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: hall (a hall as high and as hard as the turbine hall) | `audio/room/hall_pop_concrete_01.ogg`, `audio/room/hall_pop_concrete_02.ogg`, `audio/room/hall_pop_concrete_03.ogg`, `audio/room/hall_pop_wood_01.ogg`, `audio/room/hall_pop_wood_02.ogg`, `audio/room/hall_land_light_01.ogg`, `audio/room/hall_land_light_02.ogg`, `audio/room/hall_land_light_03.ogg`, `audio/room/hall_land_heavy_01.ogg`, `audio/room/hall_land_heavy_02.ogg`, `audio/room/hall_land_heavy_03.ogg`, `audio/room/hall_land_wood_01.ogg`, `audio/room/hall_land_wood_02.ogg`, `audio/room/hall_land_sketchy_01.ogg`, `audio/room/hall_land_sketchy_02.ogg`, `audio/room/hall_lock_metal_01.ogg`, `audio/room/hall_lock_metal_02.ogg`, `audio/room/hall_lock_metal_03.ogg`, `audio/room/hall_lock_concrete_01.ogg`, `audio/room/hall_lock_concrete_02.ogg`, `audio/room/hall_coping_clack_01.ogg`, `audio/room/hall_coping_clack_02.ogg`, `audio/room/hall_board_tumble_01.ogg`, `audio/room/hall_board_tumble_02.ogg`, `audio/room/hall_board_tumble_03.ogg`, `audio/room/hall_board_hit_wall_01.ogg`, `audio/room/hall_board_hit_wall_02.ogg`, `audio/room/hall_bail_01.ogg`, `audio/room/hall_bail_02.ogg`, `audio/room/hall_bail_03.ogg`, `audio/room/hall_catch_01.ogg`, `audio/room/hall_catch_02.ogg`, `audio/room/hall_set_down_01.ogg`, `audio/room/hall_set_down_02.ogg`, `audio/room/hall_kerb_bump_01.ogg`, `audio/room/hall_kerb_bump_02.ogg`, `audio/room/hall_crack_one_01.ogg`, `audio/room/hall_crack_one_02.ogg`, `audio/room/hall_push_01.ogg`, `audio/room/hall_push_02.ogg`, `audio/room/hall_board_tap_01.ogg`, `audio/room/hall_flick_01.ogg`, `audio/room/hall_roll_smooth_01.ogg`, `audio/room/hall_roll_rough_01.ogg`, `audio/room/hall_roll_brick_01.ogg`, `audio/room/hall_roll_slabs_01.ogg`, `audio/room/hall_roll_wood_01.ogg`, `audio/room/hall_roll_metal_01.ogg`, `audio/room/hall_grind_metal_01.ogg`, `audio/room/hall_grind_concrete_01.ogg`, `audio/room/hall_slide_metal_01.ogg`, `audio/room/hall_slide_ledge_01.ogg`, `audio/room/hall_powerslide_01.ogg`, `audio/room/hall_scrape_01.ogg` |
| “Hoffmann Lime Kiln (Langcliffe, UK) (impulse responses)” | www.openairlib.net, Audiolab, University of York, Jack Smith, Juan García, Hashim Riaz, Pau Rosell | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=518 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: tunnel (a low brick vault, open at its ends: the undercroft) | `audio/room/tunnel_pop_concrete_01.ogg`, `audio/room/tunnel_pop_concrete_02.ogg`, `audio/room/tunnel_pop_concrete_03.ogg`, `audio/room/tunnel_pop_wood_01.ogg`, `audio/room/tunnel_pop_wood_02.ogg`, `audio/room/tunnel_land_light_01.ogg`, `audio/room/tunnel_land_light_02.ogg`, `audio/room/tunnel_land_light_03.ogg`, `audio/room/tunnel_land_heavy_01.ogg`, `audio/room/tunnel_land_heavy_02.ogg`, `audio/room/tunnel_land_heavy_03.ogg`, `audio/room/tunnel_land_wood_01.ogg`, `audio/room/tunnel_land_wood_02.ogg`, `audio/room/tunnel_land_sketchy_01.ogg`, `audio/room/tunnel_land_sketchy_02.ogg`, `audio/room/tunnel_lock_metal_01.ogg`, `audio/room/tunnel_lock_metal_02.ogg`, `audio/room/tunnel_lock_metal_03.ogg`, `audio/room/tunnel_lock_concrete_01.ogg`, `audio/room/tunnel_lock_concrete_02.ogg`, `audio/room/tunnel_coping_clack_01.ogg`, `audio/room/tunnel_coping_clack_02.ogg`, `audio/room/tunnel_board_tumble_01.ogg`, `audio/room/tunnel_board_tumble_02.ogg`, `audio/room/tunnel_board_tumble_03.ogg`, `audio/room/tunnel_board_hit_wall_01.ogg`, `audio/room/tunnel_board_hit_wall_02.ogg`, `audio/room/tunnel_bail_01.ogg`, `audio/room/tunnel_bail_02.ogg`, `audio/room/tunnel_bail_03.ogg`, `audio/room/tunnel_catch_01.ogg`, `audio/room/tunnel_catch_02.ogg`, `audio/room/tunnel_set_down_01.ogg`, `audio/room/tunnel_set_down_02.ogg`, `audio/room/tunnel_kerb_bump_01.ogg`, `audio/room/tunnel_kerb_bump_02.ogg`, `audio/room/tunnel_crack_one_01.ogg`, `audio/room/tunnel_crack_one_02.ogg`, `audio/room/tunnel_push_01.ogg`, `audio/room/tunnel_push_02.ogg`, `audio/room/tunnel_board_tap_01.ogg`, `audio/room/tunnel_flick_01.ogg`, `audio/room/tunnel_roll_smooth_01.ogg`, `audio/room/tunnel_roll_rough_01.ogg`, `audio/room/tunnel_roll_brick_01.ogg`, `audio/room/tunnel_roll_slabs_01.ogg`, `audio/room/tunnel_roll_wood_01.ogg`, `audio/room/tunnel_roll_metal_01.ogg`, `audio/room/tunnel_grind_metal_01.ogg`, `audio/room/tunnel_grind_concrete_01.ogg`, `audio/room/tunnel_slide_metal_01.ogg`, `audio/room/tunnel_slide_ledge_01.ogg`, `audio/room/tunnel_powerslide_01.ogg`, `audio/room/tunnel_scrape_01.ogg` |
| “Gill Heads Mine (impulse responses)” | www.openairlib.net | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=494 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: pipe (a narrow round gallery: the penstocks) | `audio/room/pipe_pop_concrete_01.ogg`, `audio/room/pipe_pop_concrete_02.ogg`, `audio/room/pipe_pop_concrete_03.ogg`, `audio/room/pipe_pop_wood_01.ogg`, `audio/room/pipe_pop_wood_02.ogg`, `audio/room/pipe_land_light_01.ogg`, `audio/room/pipe_land_light_02.ogg`, `audio/room/pipe_land_light_03.ogg`, `audio/room/pipe_land_heavy_01.ogg`, `audio/room/pipe_land_heavy_02.ogg`, `audio/room/pipe_land_heavy_03.ogg`, `audio/room/pipe_land_wood_01.ogg`, `audio/room/pipe_land_wood_02.ogg`, `audio/room/pipe_land_sketchy_01.ogg`, `audio/room/pipe_land_sketchy_02.ogg`, `audio/room/pipe_lock_metal_01.ogg`, `audio/room/pipe_lock_metal_02.ogg`, `audio/room/pipe_lock_metal_03.ogg`, `audio/room/pipe_lock_concrete_01.ogg`, `audio/room/pipe_lock_concrete_02.ogg`, `audio/room/pipe_coping_clack_01.ogg`, `audio/room/pipe_coping_clack_02.ogg`, `audio/room/pipe_board_tumble_01.ogg`, `audio/room/pipe_board_tumble_02.ogg`, `audio/room/pipe_board_tumble_03.ogg`, `audio/room/pipe_board_hit_wall_01.ogg`, `audio/room/pipe_board_hit_wall_02.ogg`, `audio/room/pipe_bail_01.ogg`, `audio/room/pipe_bail_02.ogg`, `audio/room/pipe_bail_03.ogg`, `audio/room/pipe_catch_01.ogg`, `audio/room/pipe_catch_02.ogg`, `audio/room/pipe_set_down_01.ogg`, `audio/room/pipe_set_down_02.ogg`, `audio/room/pipe_kerb_bump_01.ogg`, `audio/room/pipe_kerb_bump_02.ogg`, `audio/room/pipe_crack_one_01.ogg`, `audio/room/pipe_crack_one_02.ogg`, `audio/room/pipe_push_01.ogg`, `audio/room/pipe_push_02.ogg`, `audio/room/pipe_board_tap_01.ogg`, `audio/room/pipe_flick_01.ogg`, `audio/room/pipe_roll_smooth_01.ogg`, `audio/room/pipe_roll_rough_01.ogg`, `audio/room/pipe_roll_brick_01.ogg`, `audio/room/pipe_roll_slabs_01.ogg`, `audio/room/pipe_roll_wood_01.ogg`, `audio/room/pipe_roll_metal_01.ogg`, `audio/room/pipe_grind_metal_01.ogg`, `audio/room/pipe_grind_concrete_01.ogg`, `audio/room/pipe_slide_metal_01.ogg`, `audio/room/pipe_slide_ledge_01.ogg`, `audio/room/pipe_powerslide_01.ogg`, `audio/room/pipe_scrape_01.ogg` |
| “Koli National Park – Summer (impulse responses)” | www.openairlib.net | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=577 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: yard (open ground with hard faces some way off: the forecourt and the plaza); river (open, with something across the water) | `audio/room/yard_pop_concrete_01.ogg`, `audio/room/yard_pop_concrete_02.ogg`, `audio/room/yard_pop_concrete_03.ogg`, `audio/room/yard_pop_wood_01.ogg`, `audio/room/yard_pop_wood_02.ogg`, `audio/room/yard_land_light_01.ogg`, `audio/room/yard_land_light_02.ogg`, `audio/room/yard_land_light_03.ogg`, `audio/room/yard_land_heavy_01.ogg`, `audio/room/yard_land_heavy_02.ogg`, `audio/room/yard_land_heavy_03.ogg`, `audio/room/yard_land_wood_01.ogg`, `audio/room/yard_land_wood_02.ogg`, `audio/room/yard_land_sketchy_01.ogg`, `audio/room/yard_land_sketchy_02.ogg`, `audio/room/yard_lock_metal_01.ogg`, `audio/room/yard_lock_metal_02.ogg`, `audio/room/yard_lock_metal_03.ogg`, `audio/room/yard_lock_concrete_01.ogg`, `audio/room/yard_lock_concrete_02.ogg`, `audio/room/yard_coping_clack_01.ogg`, `audio/room/yard_coping_clack_02.ogg`, `audio/room/yard_board_tumble_01.ogg`, `audio/room/yard_board_tumble_02.ogg`, `audio/room/yard_board_tumble_03.ogg`, `audio/room/yard_board_hit_wall_01.ogg`, `audio/room/yard_board_hit_wall_02.ogg`, `audio/room/yard_bail_01.ogg`, `audio/room/yard_bail_02.ogg`, `audio/room/yard_bail_03.ogg`, `audio/room/yard_catch_01.ogg`, `audio/room/yard_catch_02.ogg`, `audio/room/yard_set_down_01.ogg`, `audio/room/yard_set_down_02.ogg`, `audio/room/yard_kerb_bump_01.ogg`, `audio/room/yard_kerb_bump_02.ogg`, `audio/room/yard_crack_one_01.ogg`, `audio/room/yard_crack_one_02.ogg`, `audio/room/yard_push_01.ogg`, `audio/room/yard_push_02.ogg`, `audio/room/yard_board_tap_01.ogg`, `audio/room/yard_flick_01.ogg`, `audio/room/river_pop_concrete_01.ogg`, `audio/room/river_pop_concrete_02.ogg`, `audio/room/river_pop_concrete_03.ogg`, `audio/room/river_pop_wood_01.ogg`, `audio/room/river_pop_wood_02.ogg`, `audio/room/river_land_light_01.ogg`, `audio/room/river_land_light_02.ogg`, `audio/room/river_land_light_03.ogg`, `audio/room/river_land_heavy_01.ogg`, `audio/room/river_land_heavy_02.ogg`, `audio/room/river_land_heavy_03.ogg`, `audio/room/river_land_wood_01.ogg`, `audio/room/river_land_wood_02.ogg`, `audio/room/river_land_sketchy_01.ogg`, `audio/room/river_land_sketchy_02.ogg`, `audio/room/river_lock_metal_01.ogg`, `audio/room/river_lock_metal_02.ogg`, `audio/room/river_lock_metal_03.ogg`, `audio/room/river_lock_concrete_01.ogg`, `audio/room/river_lock_concrete_02.ogg`, `audio/room/river_coping_clack_01.ogg`, `audio/room/river_coping_clack_02.ogg`, `audio/room/river_board_tumble_01.ogg`, `audio/room/river_board_tumble_02.ogg`, `audio/room/river_board_tumble_03.ogg`, `audio/room/river_board_hit_wall_01.ogg`, `audio/room/river_board_hit_wall_02.ogg`, `audio/room/river_bail_01.ogg`, `audio/room/river_bail_02.ogg`, `audio/room/river_bail_03.ogg`, `audio/room/river_catch_01.ogg`, `audio/room/river_catch_02.ogg`, `audio/room/river_set_down_01.ogg`, `audio/room/river_set_down_02.ogg`, `audio/room/river_kerb_bump_01.ogg`, `audio/room/river_kerb_bump_02.ogg`, `audio/room/river_crack_one_01.ogg`, `audio/room/river_crack_one_02.ogg`, `audio/room/river_push_01.ogg`, `audio/room/river_push_02.ogg`, `audio/room/river_board_tap_01.ogg`, `audio/room/river_flick_01.ogg` |
| “Troller’s Gill (impulse responses)” | www.openairlib.net | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=745 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: bowl (between faces of rock: the basin's walls); channel (a narrow gorge: the tailrace) | `audio/room/bowl_pop_concrete_01.ogg`, `audio/room/bowl_pop_concrete_02.ogg`, `audio/room/bowl_pop_concrete_03.ogg`, `audio/room/bowl_pop_wood_01.ogg`, `audio/room/bowl_pop_wood_02.ogg`, `audio/room/bowl_land_light_01.ogg`, `audio/room/bowl_land_light_02.ogg`, `audio/room/bowl_land_light_03.ogg`, `audio/room/bowl_land_heavy_01.ogg`, `audio/room/bowl_land_heavy_02.ogg`, `audio/room/bowl_land_heavy_03.ogg`, `audio/room/bowl_land_wood_01.ogg`, `audio/room/bowl_land_wood_02.ogg`, `audio/room/bowl_land_sketchy_01.ogg`, `audio/room/bowl_land_sketchy_02.ogg`, `audio/room/bowl_lock_metal_01.ogg`, `audio/room/bowl_lock_metal_02.ogg`, `audio/room/bowl_lock_metal_03.ogg`, `audio/room/bowl_lock_concrete_01.ogg`, `audio/room/bowl_lock_concrete_02.ogg`, `audio/room/bowl_coping_clack_01.ogg`, `audio/room/bowl_coping_clack_02.ogg`, `audio/room/bowl_board_tumble_01.ogg`, `audio/room/bowl_board_tumble_02.ogg`, `audio/room/bowl_board_tumble_03.ogg`, `audio/room/bowl_board_hit_wall_01.ogg`, `audio/room/bowl_board_hit_wall_02.ogg`, `audio/room/bowl_bail_01.ogg`, `audio/room/bowl_bail_02.ogg`, `audio/room/bowl_bail_03.ogg`, `audio/room/bowl_catch_01.ogg`, `audio/room/bowl_catch_02.ogg`, `audio/room/bowl_set_down_01.ogg`, `audio/room/bowl_set_down_02.ogg`, `audio/room/bowl_kerb_bump_01.ogg`, `audio/room/bowl_kerb_bump_02.ogg`, `audio/room/bowl_crack_one_01.ogg`, `audio/room/bowl_crack_one_02.ogg`, `audio/room/bowl_push_01.ogg`, `audio/room/bowl_push_02.ogg`, `audio/room/bowl_board_tap_01.ogg`, `audio/room/bowl_flick_01.ogg`, `audio/room/bowl_roll_smooth_01.ogg`, `audio/room/bowl_roll_rough_01.ogg`, `audio/room/bowl_roll_brick_01.ogg`, `audio/room/bowl_roll_slabs_01.ogg`, `audio/room/bowl_roll_wood_01.ogg`, `audio/room/bowl_roll_metal_01.ogg`, `audio/room/bowl_grind_metal_01.ogg`, `audio/room/bowl_grind_concrete_01.ogg`, `audio/room/bowl_slide_metal_01.ogg`, `audio/room/bowl_slide_ledge_01.ogg`, `audio/room/bowl_powerslide_01.ogg`, `audio/room/bowl_scrape_01.ogg`, `audio/room/channel_pop_concrete_01.ogg`, `audio/room/channel_pop_concrete_02.ogg`, `audio/room/channel_pop_concrete_03.ogg`, `audio/room/channel_pop_wood_01.ogg`, `audio/room/channel_pop_wood_02.ogg`, `audio/room/channel_land_light_01.ogg`, `audio/room/channel_land_light_02.ogg`, `audio/room/channel_land_light_03.ogg`, `audio/room/channel_land_heavy_01.ogg`, `audio/room/channel_land_heavy_02.ogg`, `audio/room/channel_land_heavy_03.ogg`, `audio/room/channel_land_wood_01.ogg`, `audio/room/channel_land_wood_02.ogg`, `audio/room/channel_land_sketchy_01.ogg`, `audio/room/channel_land_sketchy_02.ogg`, `audio/room/channel_lock_metal_01.ogg`, `audio/room/channel_lock_metal_02.ogg`, `audio/room/channel_lock_metal_03.ogg`, `audio/room/channel_lock_concrete_01.ogg`, `audio/room/channel_lock_concrete_02.ogg`, `audio/room/channel_coping_clack_01.ogg`, `audio/room/channel_coping_clack_02.ogg`, `audio/room/channel_board_tumble_01.ogg`, `audio/room/channel_board_tumble_02.ogg`, `audio/room/channel_board_tumble_03.ogg`, `audio/room/channel_board_hit_wall_01.ogg`, `audio/room/channel_board_hit_wall_02.ogg`, `audio/room/channel_bail_01.ogg`, `audio/room/channel_bail_02.ogg`, `audio/room/channel_bail_03.ogg`, `audio/room/channel_catch_01.ogg`, `audio/room/channel_catch_02.ogg`, `audio/room/channel_set_down_01.ogg`, `audio/room/channel_set_down_02.ogg`, `audio/room/channel_kerb_bump_01.ogg`, `audio/room/channel_kerb_bump_02.ogg`, `audio/room/channel_crack_one_01.ogg`, `audio/room/channel_crack_one_02.ogg`, `audio/room/channel_push_01.ogg`, `audio/room/channel_push_02.ogg`, `audio/room/channel_board_tap_01.ogg`, `audio/room/channel_flick_01.ogg` |
| “Abies Grandis Forest, Wheldrake Wood (impulse responses)” | www.openairlib.net | CC BY 4.0 | https://www.openair.hosted.york.ac.uk/?page_id=1293 | 2026-11-27 | the game's own recordings of skateboarding were run through it (convolution), without its direct sound; stands for: open (trees) | `audio/room/open_pop_concrete_01.ogg`, `audio/room/open_pop_concrete_02.ogg`, `audio/room/open_pop_concrete_03.ogg`, `audio/room/open_pop_wood_01.ogg`, `audio/room/open_pop_wood_02.ogg`, `audio/room/open_land_light_01.ogg`, `audio/room/open_land_light_02.ogg`, `audio/room/open_land_light_03.ogg`, `audio/room/open_land_heavy_01.ogg`, `audio/room/open_land_heavy_02.ogg`, `audio/room/open_land_heavy_03.ogg`, `audio/room/open_land_wood_01.ogg`, `audio/room/open_land_wood_02.ogg`, `audio/room/open_land_sketchy_01.ogg`, `audio/room/open_land_sketchy_02.ogg`, `audio/room/open_lock_metal_01.ogg`, `audio/room/open_lock_metal_02.ogg`, `audio/room/open_lock_metal_03.ogg`, `audio/room/open_lock_concrete_01.ogg`, `audio/room/open_lock_concrete_02.ogg`, `audio/room/open_coping_clack_01.ogg`, `audio/room/open_coping_clack_02.ogg`, `audio/room/open_board_tumble_01.ogg`, `audio/room/open_board_tumble_02.ogg`, `audio/room/open_board_tumble_03.ogg`, `audio/room/open_board_hit_wall_01.ogg`, `audio/room/open_board_hit_wall_02.ogg`, `audio/room/open_bail_01.ogg`, `audio/room/open_bail_02.ogg`, `audio/room/open_bail_03.ogg`, `audio/room/open_catch_01.ogg`, `audio/room/open_catch_02.ogg`, `audio/room/open_set_down_01.ogg`, `audio/room/open_set_down_02.ogg`, `audio/room/open_kerb_bump_01.ogg`, `audio/room/open_kerb_bump_02.ogg`, `audio/room/open_crack_one_01.ogg`, `audio/room/open_crack_one_02.ogg`, `audio/room/open_push_01.ogg`, `audio/room/open_push_02.ogg`, `audio/room/open_board_tap_01.ogg`, `audio/room/open_flick_01.ogg` |

## Ambience

Beds for the place: water, wind, birds, trains, people. Made the same way.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Thames Path, Reading, UK - Caversham Wier” | Richard Bentley | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_37840_43304 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/river_01.ogg` |
| “River from a distance” | MicheleFalleri | CC0 1.0 | https://freesound.org/people/MicheleFalleri/sounds/578444/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/river_02.ogg` |
| “Eisenbütteler Str. 23, 38122 Braunschweig, Germany - Water rushing over stones and concrete from the weir” | Peter Cusack | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_59171_67900 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/river_03.ogg` |
| “Gufufoss, Seyðisfjörður, Island - Gufufoss” | yankrticka | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_58662_67311 | 2026-11-27 | cut, high-passed, looped, levelled | `audio/amb/falls_01.ogg` |
| “Sixt-Fer-à-Cheval, Auvergne-Rhône-Alpes, France - Sixt-Fer-à-Cheval - Cascade du Liaret” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_72832_85026 | 2026-11-27 | cut, high-passed, looped, levelled | `audio/amb/falls_02.ogg` |
| “Lithuania, Kavarskas, at the dam” | alas23/sala | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_17442_20297 | 2026-11-27 | cut, high-passed, looped, levelled | `audio/amb/roar_01.ogg` |
| “Deep sounding waterfall beside the Amber Museum, Bednarska 2, 80-848 Gdańsk, Poland - Deep sounding waterfall beside the Amber Museum” | Peter Cusack | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_66490_76881 | 2026-11-27 | cut, high-passed, looped, levelled | `audio/amb/roar_02.ogg` |
| “city hum night 160505_00.wav” | klankbeeld | CC BY 4.0 | https://freesound.org/people/klankbeeld/sounds/346658/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/city_hum_01.ogg` |
| “City Background Tone / Mono” | sons_pt | CC BY 4.0 | https://freesound.org/people/sons_pt/sounds/255520/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/city_hum_02.ogg` |
| “New year's day first light, from nowhere rooks flock across the sky in hundreds, 15 Rectory St, Halesworth IP19 8BS, UK - New year's day first light, from nowhere rooks flock across the sky in hundreds” | Peter Cusack | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_62560_71986 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/autumn_birds_01.ogg` |
| “28130 Maintenon, France - Crows war” | Vincent Duseigne | CC BY 3.0 | https://archive.org/details/aporee_34538_39703 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/autumn_birds_02.ogg` |
| “Calm autumn forest SHORT 01 NL 201106_0204.wav” | klankbeeld | CC BY 4.0 | https://freesound.org/people/klankbeeld/sounds/544126/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/autumn_birds_03.ogg` |
| “Long Lane, Ackworth, West Yorkshire, UK - Strong wind in dry oak leaves” | RorySmith | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_26999_31125 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/wind_trees_01.ogg` |
| “Utena, Lithuania, close to dried leaves” | alas23/sala | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_52016_59395 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/wind_trees_02.ogg` |
| “S-Bahn Berlin - Trains pass overhead over a metal bridge, rumbling” | Pfannkuchn | CC BY 4.0 | https://freesound.org/people/Pfannkuchn/sounds/560909/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/train_viaduct_01.ogg`, `audio/amb/train_viaduct_02.ogg`, `audio/amb/train_viaduct_03.ogg` |
| “Trains Pass By Viaduct” | CineBites | CC BY 4.0 | https://freesound.org/people/CineBites/sounds/545872/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/train_viaduct_04.ogg` |
| “Brugmanpad 4101, 4101 AM Culemborg, Netherlands - Train bridge, boats on river” | Justin Bennett | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_58201_66727 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/train_viaduct_05.ogg` |
| “RoomTone Hall 32x8x3 AC SHORT 130626_01.wav” | klankbeeld | CC BY 4.0 | https://freesound.org/people/klankbeeld/sounds/212137/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/hall_tone_01.ogg`, `audio/amb/hall_tone_02.ogg` |
| “Water Drips (Viaduct Ambience)” | CineBites | CC BY 4.0 | https://freesound.org/people/CineBites/sounds/545844/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/viaduct_01.ogg` |
| “Madeira, Levada do Norte - cave” | maciej janasik | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_28106_32385 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/drips_01.ogg` |
| “Pilėnų g. 38, Ringaudai, Lithuania - Water dripping inside manhole” | Marius Paulikas | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_51884_59251 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/drips_02.ogg` |
| “Water_dripping_echoing.wav” | deleted_user_2104797 | CC0 1.0 | https://freesound.org/people/deleted_user_2104797/sounds/166326/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/drips_03.ogg` |
| “Seagulls / gaviotas clean wildtrack.WAV” | Soojay | CC0 1.0 | https://freesound.org/people/Soojay/sounds/462462/ | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/gulls_01.ogg` |
| “Boulevard du Bassin Napoléon, Zone industrialo-portuaire - Gare Maritime de Boulogne/mer” | Jean-François CAVRO | Public Domain Mark 1.0 (as its uploader marked it) | https://archive.org/details/aporee_67707_78376 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/gulls_02.ogg` |
| “Arcole Brindeau, 76600 Le Havre, France - The gulls” | Vincent Duseigne | CC BY 3.0 | https://archive.org/details/aporee_32837_37737 | 2026-11-25 | cut, high-passed, looped, levelled | `audio/amb/gulls_03.ogg` |

## Music

Nothing is cut or mixed. Songs play as the game's radio. A film with a song in it is another matter: see Share-alike.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “erik” (from virgo indigo, 2014) | Fog Lake | CC BY 4.0 | https://foglake.bandcamp.com/track/erik-2 | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/fog-lake-erik.ogg` |
| “The Days Go Slow” (from Harbour, 2016) | Unheard Music Concepts | CC BY 4.0 | https://freemusicarchive.org/music/Unheard_Music_Concepts/Harbour/UnheardMusicConcepts__02_The_Days_Go_Slow | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/unheard-music-concepts-the-days-go-slow.ogg` |
| “Write it Down” (from Mysteries and Secrets Unzipped: Soundtrack, 2012) | Square People | CC BY 4.0 | https://squarepeople.bandcamp.com/track/write-it-down | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/square-people-write-it-down.ogg` |
| “Kaos o MoMa” (from Kaos O Labo (Piece of Wood), 2015) | Salmo | CC BY 4.0 (share-alike on the artist's other page: BY-SA 4.0 on Bandcamp) | https://freemusicarchive.org/music/Salmo/Kaos_O_Labo_Piece_of_Wood/07_Kaos_o_MoMa | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness, from 43 s | `audio/music/salmo-kaos-o-moma.ogg` |
| “My Always Mood” (from Directionless EP, 2011) | Broke For Free | CC BY 3.0 (4.0 on Bandcamp) | https://archive.org/details/DirectionlessEP | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness, from 22.6 s | `audio/music/broke-for-free-my-always-mood.ogg` |
| “We All Fall Down” (from Just Had To Let You Know, 2011) | Lorenzo's Music | CC BY-SA 3.0 (share-alike; 4.0 on Bandcamp) | https://freemusicarchive.org/music/Lorenzos_Music/Just_Had_To_Let_You_Know/Lorenzos_Music_-_Just_Had_To_Let_You_Know_-_03_We_All_Fall_Down | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/lorenzos-music-we-all-fall-down.ogg` |
| “Run Run” (from Cyan Memories, 2016) | Yellow Cop | CC BY-SA 4.0 (share-alike) | https://yellowcopmx.bandcamp.com/album/cyan-memories | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/yellow-cop-run-run.ogg` |
| “Orbiting A Distant Planet” (from End of Line, 2011) | Quantum Jazz | CC BY-SA 4.0 (share-alike; 3.0 on FMA) | https://freemusicarchive.org/music/Quantum_Jazz/End_of_Line/07_-_Quantum_Jazz_-_Orbiting_A_Distant_Planet | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/quantum-jazz-orbiting-a-distant-planet.ogg` |
| “One For Brownie” (from A Lil Sumthin' Sumthin', 2012) | The Good Lawdz | CC BY-SA 4.0 (share-alike; 3.0 on FMA and archive.org) | https://thegoodlawdz.bandcamp.com/track/one-for-brownie | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness, from 137 s | `audio/music/the-good-lawdz-one-for-brownie.ogg` |
| “2/3 Straight Edge” (from MMXVI, 2016) | Angstbreaker | CC BY-SA 4.0 (share-alike) | https://freemusicarchive.org/music/Angstbreaker/MMXVI_1810/Angstbreaker-MMXVI-04-Two-Thirds-Straight-Edge | 2026-11-25 | coded again as Ogg Vorbis, 1.5 dB lower; not cut or mixed; played at one loudness | `audio/music/angstbreaker-two-thirds-straight-edge.ogg` |

## Trees, plants and fittings

What was done to each is in the row; the desk's own record is `research/sources_art.md`.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Amazon Lumberyard Bistro” (Open Research Content Archive (ORCA), July 2017: the lime tree) | Amazon Lumberyard | CC BY 4.0 | https://developer.nvidia.com/orca/amazon-lumberyard-bistro | 2026-11-25 | trunk slimmed and lifted, leaves re-coloured for autumn, leaf cards re-drawn as clumps for distance, impostors drawn | `art/tex/bark_a.res`, `art/tex/bark_n.res`, `art/tex/leaf_cluster.res`, `art/tex/leaf_lime.res`, `art/tex/trees_far_a.res`, `art/tex/trees_far_n.res`, `art/props/props.res` |
| “Oak Tree” (Sketchfab, by way of Objaverse) | BazukaliKartal | CC BY 4.0 | https://sketchfab.com/3d-models/caf081828df84d7cbb07b4107991facc | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked; only as pictures of far trees | `art/tex/trees_far_a.res`, `art/tex/trees_far_n.res` |
| “Crane hook” (Sketchfab, by way of Objaverse) | windowsmobile | CC BY 4.0 | https://sketchfab.com/3d-models/43c6b3bccd3d4bc6b5c68b3ec79626d3 | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked | `art/tex/p_crane_hook_scan_a.res`, `art/tex/p_crane_hook_scan_n.res`, `art/props/props.res` |
| “oak trees” (Sketchfab, by way of Objaverse) | bumstrum | CC BY 4.0 | https://sketchfab.com/3d-models/d841c3bcc5324daebee50f45619e05fc | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked; only as pictures of far trees | `art/tex/trees_far_a.res`, `art/tex/trees_far_n.res` |
| “POPLAR TREE - HIGHT TEXTURE LOW-POLY MODEL” (Sketchfab, by way of Objaverse) | evseevdaniil0011 | CC BY 4.0 | https://sketchfab.com/3d-models/ec7c1d301bbc43dca5fe5f0650148d13 | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked; only as pictures of far trees | `art/tex/trees_far_a.res`, `art/tex/trees_far_n.res` |
| “Grass patches” (Sketchfab, by way of Objaverse) | bumstrum | CC BY 4.0 | https://sketchfab.com/3d-models/6952780b80594a31aab2dedf7249a47a | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked | `art/tex/p_grass_dry_patches_a.res`, `art/tex/p_grass_dry_patches_n.res`, `art/props/props.res` |
| “Real Bush” (Sketchfab, by way of Objaverse) | marblesstudio | CC BY 4.0 | https://sketchfab.com/3d-models/62618c3260b142cfb7ef499d75a8d21a | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked | `art/tex/p_grass_tufts_dry_a.res`, `art/tex/p_grass_tufts_dry_n.res`, `art/props/props.res` |
| “Street Lamp” (Sketchfab, by way of Objaverse) | bez_glaza | CC BY 4.0 | https://sketchfab.com/3d-models/6881aa1e84b047d79860fa9297e05e22 | 2026-11-25 | reduced, recoloured, levels of detail made, textures repacked | `art/tex/p_street_lamp_iron_a.res`, `art/tex/p_street_lamp_iron_n.res`, `art/props/props.res` |
| “dandelion_01” (Poly Haven) | Rob Tuytel, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/dandelion_01 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_dandelion_01_a.res`, `art/tex/p_dandelion_01_n.res`, `art/props/props.res` |
| “fern_02” (Poly Haven) | Rob Tuytel, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/fern_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_fern_02_a.res`, `art/tex/p_fern_02_n.res`, `art/props/props.res` |
| “grass_medium_02” (Poly Haven) | Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/grass_medium_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_grass_medium_02_a.res`, `art/tex/p_grass_medium_02_n.res`, `art/props/props.res` |
| “hanging_industrial_lamp” (Poly Haven) | Kuutti Siitonen | CC0 1.0 | https://polyhaven.com/a/hanging_industrial_lamp | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_hanging_industrial_lamp1_a.res`, `art/tex/p_hanging_industrial_lamp1_n.res`, `art/tex/p_hanging_industrial_lamp_a.res`, `art/tex/p_hanging_industrial_lamp_n.res`, `art/props/props.res` |
| “nettle_plant” (Poly Haven) | Rob Tuytel, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/nettle_plant | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_nettle_plant_a.res`, `art/tex/p_nettle_plant_n.res`, `art/props/props.res` |
| “shrub_02” (Poly Haven) | Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/shrub_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_shrub_02_a.res`, `art/tex/p_shrub_02_n.res`, `art/props/props.res` |
| “weed_plant_02” (Poly Haven) | Rob Tuytel, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/weed_plant_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_weed_plant_02_a.res`, `art/tex/p_weed_plant_02_n.res`, `art/props/props.res` |

## Surfaces

Photographed surfaces, recoloured and packed for the engine.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “brushed_concrete” (Poly Haven) | Dario Barresi, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/brushed_concrete | 2026-11-25 | recoloured, flattened, repacked | `art/tex/conc_brushed_a.res`, `art/tex/conc_brushed_n.res` |
| “concrete_floor_worn_001” (Poly Haven) | Dimitrios Savva, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/concrete_floor_worn_001 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/conc_smooth_a.res`, `art/tex/conc_smooth_n.res`, `art/tex/tile_floor_a.res`, `art/tex/tile_floor_n.res` |
| “concrete_layers” (Poly Haven) | Amal Kumar | CC0 1.0 | https://polyhaven.com/a/concrete_layers | 2026-11-25 | recoloured, flattened, repacked | `art/tex/conc_rough_a.res`, `art/tex/conc_rough_n.res` |
| “concrete_layers_02” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/concrete_layers_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/conc_board_a.res`, `art/tex/conc_board_n.res` |
| “cracked_concrete_02” (Poly Haven) | Charlotte Baglioni | CC0 1.0 | https://polyhaven.com/a/cracked_concrete_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/conc_cracked_a.res`, `art/tex/conc_cracked_n.res`, `art/tex/cracks.res` |
| “asphalt_02” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/asphalt_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/cracks.res` |
| “DiamondPlate009” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=DiamondPlate009 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_covers_a.res`, `art/tex/p_covers_n.res`, `art/tex/tread_a.res`, `art/tex/tread_n.res`, `art/props/props.res` |
| “dry_decay_leaves” (Poly Haven) | Amal Kumar | CC0 1.0 | https://polyhaven.com/a/dry_decay_leaves | 2026-11-25 | recoloured, flattened, repacked | `art/tex/leaf_dry_a.res`, `art/tex/leaf_dry_n.res` |
| “Granite002B” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Granite002B | 2026-11-25 | recoloured, flattened, repacked | `art/tex/granite_a.res`, `art/tex/granite_n.res` |
| “gravel_floor_02” (Poly Haven) | Jenelle van Heerden, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/gravel_floor_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/gravel_a.res`, `art/tex/gravel_n.res` |
| “green_metal_rust” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/green_metal_rust | 2026-11-25 | recoloured, flattened, repacked | `art/tex/paint_black_a.res`, `art/tex/paint_black_n.res`, `art/tex/paint_brown_a.res`, `art/tex/paint_brown_n.res`, `art/tex/paint_cream_a.res`, `art/tex/paint_cream_n.res`, `art/tex/paint_green_a.res`, `art/tex/paint_green_n.res`, `art/tex/paint_red_a.res`, `art/tex/paint_red_n.res`, `art/tex/paint_works_a.res`, `art/tex/paint_works_n.res`, `art/tex/paint_yellow_a.res`, `art/tex/paint_yellow_n.res` |
| “grey_roof_tiles_02” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/grey_roof_tiles_02 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/slate_a.res`, `art/tex/slate_n.res` |
| “large_sandstone_blocks_01” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/large_sandstone_blocks_01 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stone_rust_a.res`, `art/tex/stone_rust_n.res` |
| “LeafSet008” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet008 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/leaf_atlas.res` |
| “LeafSet017” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet017 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/ivy.res` |
| “LeafSet021” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet021 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/leaf_atlas.res` |
| “LeafSet027” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet027 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/ivy.res`, `art/tex/leaf_atlas.res` |
| “LeafSet028” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet028 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/ivy.res` |
| “LeafSet029” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet029 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/ivy.res` |
| “LeafSet030” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=LeafSet030 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/leaf_atlas.res` |
| “Leaking001” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Leaking001 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stains.res` |
| “Leaking003” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Leaking003 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stains.res` |
| “Leaking006” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Leaking006 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stains.res` |
| “Leaking010A” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Leaking010A | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stains.res` |
| “leaves_forest_ground” (Poly Haven) | Dario Barresi, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/leaves_forest_ground | 2026-11-25 | recoloured, flattened, repacked | `art/tex/leaf_bed_a.res`, `art/tex/leaf_bed_n.res` |
| “ManholeCover005” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=ManholeCover005 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_covers_a.res`, `art/tex/p_covers_n.res`, `art/props/props.res` |
| “ManholeCover011” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=ManholeCover011 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/p_covers_a.res`, `art/tex/p_covers_n.res`, `art/props/props.res` |
| “medieval_blocks_03” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/medieval_blocks_03 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/stone_wall_a.res`, `art/tex/stone_wall_n.res` |
| “Metal046B” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Metal046B | 2026-11-25 | recoloured, flattened, repacked | `art/tex/iron_a.res`, `art/tex/iron_n.res` |
| “Metal058B” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Metal058B | 2026-11-25 | recoloured, flattened, repacked | `art/tex/verdigris_a.res`, `art/tex/verdigris_n.res` |
| “Metal062C” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Metal062C | 2026-11-25 | recoloured, flattened, repacked | `art/tex/galv_a.res`, `art/tex/galv_n.res` |
| “MetalPlates013” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=MetalPlates013 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/rivet_plate_a.res`, `art/tex/rivet_plate_n.res` |
| “Moss002” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Moss002 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/moss_a.res`, `art/tex/moss_n.res` |
| “PaintedPlaster006” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=PaintedPlaster006 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/paint_wall_a.res`, `art/tex/paint_wall_n.res`, `art/tex/plaster_a.res`, `art/tex/plaster_n.res` |
| “PavingStones114” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=PavingStones114 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/brick_sett_a.res`, `art/tex/brick_sett_n.res` |
| “PavingStones123” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=PavingStones123 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/brick_pave_a.res`, `art/tex/brick_pave_n.res` |
| “peeling_painted_wall” (Poly Haven) | Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/peeling_painted_wall | 2026-11-25 | recoloured, flattened, repacked | `art/tex/white_paint_a.res`, `art/tex/white_paint_n.res` |
| “red_brick_03” (Poly Haven) | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/red_brick_03 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/brick_bare_a.res`, `art/tex/brick_bare_n.res`, `art/tex/brick_infill_a.res`, `art/tex/brick_infill_n.res`, `art/tex/brick_wall_a.res`, `art/tex/brick_wall_n.res` |
| “rusty_metal_05” (Poly Haven) | Amal Kumar | CC0 1.0 | https://polyhaven.com/a/rusty_metal_05 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/rust_a.res`, `art/tex/rust_n.res` |
| “Tiles032” (ambientCG) | Lennart Demes (ambientCG) | CC0 1.0 | https://ambientcg.com/view?id=Tiles032 | 2026-11-25 | recoloured, flattened, repacked | `art/tex/tile_cream_a.res`, `art/tex/tile_cream_n.res`, `art/tex/tile_green_a.res`, `art/tex/tile_green_n.res` |
| “weathered_planks” (Poly Haven) | Dario Barresi, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/weathered_planks | 2026-11-25 | recoloured, flattened, repacked | `art/tex/timber_a.res`, `art/tex/timber_n.res` |
| “withered_grass” (Poly Haven) | Charlotte Baglioni | CC0 1.0 | https://polyhaven.com/a/withered_grass | 2026-11-25 | recoloured, flattened, repacked | `art/tex/grass_a.res`, `art/tex/grass_n.res` |
| “worn_corrugated_iron” (Poly Haven) | Jenelle van Heerden, Dimitrios Savva | CC0 1.0 | https://polyhaven.com/a/worn_corrugated_iron | 2026-11-25 | recoloured, flattened, repacked | `art/tex/corrugated_a.res`, `art/tex/corrugated_n.res` |

## Skies

The light of the place was baked under these two skies.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “table_mountain_1_puresky” (Poly Haven) | Greg Zaal, Jarod Guest | CC0 1.0 | https://polyhaven.com/a/table_mountain_1_puresky | 2026-11-25 | turned and warped so that its sun matches ours, sun disc removed, land and sky joined | `art/sky/sky.res`, `art/sky/strip.res`, `art/light/height.res`, `art/light/lightmap.res`, `art/light/masks.res`, `art/light/shaft_0.res`, `art/light/shaft_1.res`, `art/light/sun_depth.res`, `art/light/traffic.res`, `art/light/vol_b.res`, `art/light/vol_g.res`, `art/light/vol_l.res`, `art/light/vol_r.res`, `art/light/wet.res` |
| “autumn_hill_view” (Poly Haven) | Grzegorz Wronkowski | CC0 1.0 | https://polyhaven.com/a/autumn_hill_view | 2026-11-25 | turned and warped so that its sun matches ours, sun disc removed, land and sky joined | `art/sky/sky.res`, `art/sky/strip.res`, `art/light/height.res`, `art/light/lightmap.res`, `art/light/masks.res`, `art/light/shaft_0.res`, `art/light/shaft_1.res`, `art/light/sun_depth.res`, `art/light/traffic.res`, `art/light/vol_b.res`, `art/light/vol_g.res`, `art/light/vol_l.res`, `art/light/vol_r.res`, `art/light/wet.res` |

## Skater

The skater's model holds all of these; its loose pictures are the ones inside it.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Microsoft Rocketbox avatar library: Male_Adult_04” (head, face, eyes; Mar Gonzalez-Franco et al.) | Microsoft | MIT | https://github.com/microsoft/Microsoft-Rocketbox | 2026-11-25 | head only: neck reshaped, hair drawn in, shading added, 13 shapes of the face made from its FACS shapes | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/hero_Head_albedo.jpg`, `char/hero/hero_Head_normal.png`, `char/hero/hero_Head_orm.jpg` |
| “MakeHuman, by way of MPFB 2.0.18” (body; the tool itself is GPL and does not ship) | MakeHuman team | CC0 1.0 | https://static.makehumancommunity.org/mpfb.html | 2026-11-25 | made with the tool; arms, hands, shoulders, waist and ankles kept; the clothes were draped on it | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/cloth.bin`, `char/hero/hero_Skin_albedo.jpg`, `char/hero/hero_Skin_normal.png`, `char/hero/hero_Skin_orm.jpg` |
| “young_african_male” (MakeHuman system assets) | Data Collection AB; Joel Palmius; Jonas Hauquier | CC0 1.0 | https://files2.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip | 2026-11-25 | colour detail of arms and hands; repainted | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/hero_Skin_albedo.jpg` |
| “mindfront_skin_male_african_middleage” (MakeHuman community, pack skins02) | Mindfront | CC0 1.0 | http://www.makehumancommunity.org/node/526 | 2026-11-25 | bumps of the skin of arms and hands; repainted | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/hero_Skin_normal.png` |
| “High Poly Grey Beanie” (Sketchfab, by way of Objaverse) | arkify | CC BY 4.0 | https://sketchfab.com/3d-models/71b55cf7cb4c48f29e170b95b7e7bce0 | 2026-11-25 | scan of 1.2 million triangles baked on to 2,599, fitted, recoloured, its label removed | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/hero_Beanie_albedo.jpg`, `char/hero/hero_Beanie_normal.png`, `char/hero/hero_Beanie_orm.jpg` |
| “Ecco Long Lace” (shoes; Sketchfab, by way of Objaverse) | inciprocal.com | CC BY 4.0 | https://sketchfab.com/3d-models/3f35498630084bcf83add23a2fec3063 | 2026-11-25 | scan reduced to 2,600 triangles a shoe, fitted, recoloured black, its maker's marks painted out | `char/hero/hero.glb`, `char/hero/hero_bare.scn`, `char/hero/cloth.bin`, `char/hero/hero_Shoes_albedo.jpg`, `char/hero/hero_Shoes_normal.png`, `char/hero/hero_Shoes_orm.jpg` |
| “Microsoft Rocketbox avatar library: 7 avatars” (other people; Mar Gonzalez-Franco et al.) | Microsoft | MIT | https://github.com/microsoft/Microsoft-Rocketbox | 2026-11-25 | colours toned down, prints taken off the clothes, pictures reduced | `art/props/people.res` (Delivery_Male_01, Female_Adult_08, Female_Adult_12, Male_Adult_16, Male_Adult_17, Male_Adult_18, Male_Adult_20) |
| “Microsoft Rocketbox avatar library: 12 animations” (what other people do) | Microsoft | MIT | https://github.com/microsoft/Microsoft-Rocketbox | 2026-11-25 | cut, fitted to the figures, made to loop | `art/props/people.res` (m_cell_phone_textmessage, m_cheer_01, m_cheer_03, m_claphands_01, m_crouch_idle, m_gestic_listen_neutral_01, m_gestic_talk_cool, m_headphones_idle, m_sit_chair_idle_relaxed_01, m_sit_table_idle_look_around, m_sit_table_idle_relaxed_01, m_take_picture) |

## Motion

Segments of openly licensed film, followed joint by joint (`research/track`). `anim/clips.json` (names) says which clips came of which film. No segment of any other film is in the game. How he gets up after a fall was set by hand after one that has no open licence (our own part, below), and no segment of it is in the game.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “Ollie 2.ogv” (Wikimedia Commons) | Medvedev | CC BY-SA 3.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Ollie_2.ogv | 2026-11-25 | motion tracked from the film; cleaned, put on our skater | `anim/clips.json` (ollie_a) |
| “Skate montage from Paris - Vimeo.webm” (Wikimedia Commons) | Dragos Hanciu | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Skate_montage_from_Paris_-_Vimeo.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, partly mirrored | `anim/clips.json` (ollie_hi, grind50, land_turn, s_nose) |
| “Kickflip.ogv” (Wikimedia Commons) | Medvedev | CC BY-SA 3.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Kickflip.ogv | 2026-11-25 | motion tracked from the film; cleaned, put on our skater | `anim/clips.json` (kickflip, roll) |
| “Shove it.webm” (Wikimedia Commons) | TheContreOfficial | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Shove_it.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (shove) |
| “Kenyan skateboarding.webm” (Wikimedia Commons) | Drewperez1 | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Kenyan_skateboarding.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (push, manual, flip_manual, drop_land, crouch) |
| “Ollie 1.ogv” (Wikimedia Commons) | Medvedev | CC BY-SA 3.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Ollie_1.ogv | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (ollie_b) |
| “Skateboarding” (Internet Archive) | maner76 | CC0 1.0 | https://archive.org/details/mov-0036-1 | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (kick_b, varial) |
| “Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 04475.jpg to 04507” (Wikimedia Commons) | RuinDig/Yuki Uchida | CC BY 4.0 | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo | 2026-11-25 | motion tracked from the film (a burst of photographs); cleaned, put on our skater | `anim/clips.json` (heel) |
| “A Game of SKATE” (Internet Archive) | Dan Callahan | CC BY-SA 2.5 (share-alike) | https://archive.org/details/DanCallahanAGameofSKATE | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (tre) |
| “Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 05547.jpg to 05731” (Wikimedia Commons) | RuinDig/Yuki Uchida | CC BY 4.0 | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo | 2026-11-25 | motion tracked from the film (a burst of photographs); cleaned, put on our skater, mirrored | `anim/clips.json` (g_rus50, s_tail, g_five) |
| “Day of the Town (2017-09-09) - Skateboarding - 0099.webm” (Wikimedia Commons) | Zelio007 | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0099.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater | `anim/clips.json` (g_dt50) |
| “Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 02925.jpg to 03022” (Wikimedia Commons) | RuinDig/Yuki Uchida | CC BY 4.0 | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo | 2026-11-25 | motion tracked from the film (a burst of photographs); cleaned, put on our skater | `anim/clips.json` (g_oda50) |
| “Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 04183-04229 video.webm” (Wikimedia Commons) | RuinDig/Yuki Uchida | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_04183-04229_video.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater | `anim/clips.json` (g_feeble) |
| “Frontside crook.gif” (Wikimedia Commons) | Computer0001 | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Frontside_crook.gif | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (g_crook) |
| “Vans Shop Riot 2014 - Czech Rep. & Slovakia - Teaser.webm” (Wikimedia Commons) | Vans Europe | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Vans_Shop_Riot_2014_-_Czech_Rep._%26_Slovakia_-_Teaser.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (s_board) |
| “Freeride Skateboarding & Downhill Slides.webm” (Wikimedia Commons) | GravitySkateboards | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Freeride_Skateboarding_%26_Downhill_Slides.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, partly mirrored | `anim/clips.json` (s_power, s_power_b) |
| “da phat promo” (Internet Archive) | daphat | Public domain (CC dedication) | https://archive.org/details/daphatdaphatpromoDaPhat05mpeg | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (push_b) |
| “Iso-Villunen Skatepark, Tampere, Finland.webm” (Wikimedia Commons) | Mikael Maffei | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Iso-Villunen_Skatepark,_Tampere,_Finland.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (push_c) |
| “Ilosaarirock Skateboarding Competition- Best Trick.webm” (Wikimedia Commons) | Antti Makkonen | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Ilosaarirock_Skateboarding_Competition-_Best_Trick.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater, mirrored | `anim/clips.json` (n_man) |
| “Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 09889-09972 video.webm” (Wikimedia Commons) | RuinDig/Yuki Uchida | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09889-09972_video.webm | 2026-11-25 | motion tracked from the film; cleaned, put on our skater | `anim/clips.json` (g_nose) |
| “CMU Graphics Lab Motion Capture Database” (BVH conversion by Bruce Hahne, cgspeed, from https://github.com/una-dinosauria/cmu-mocap) | Carnegie Mellon University; Bruce Hahne | CMU mocap terms | https://mocap.cs.cmu.edu | 2026-11-25 | cut to one stride and to how he stands, put on our skater and on the floor; poses out of two clips shape the shirt | `anim/run.json` (16_35, 143_02), `char/hero/hero.glb` (139_02, 137_28) |
| “100STYLE” (captured motion) | Ian Mason; Sebastian Starke; Taku Komura | CC BY 4.0 | https://zenodo.org/records/8127870 | 2026-11-25 | measured: how far along a foot is in a step, in the middle of many steps, as numbers in the code; none of the motion itself is in the game | `src/game/afoot.gd` (a step of walking) |
| “Langsames Gehen” (captured motion) | TH Koeln | CC BY 4.0 | https://mocap.web.th-koeln.de | 2026-11-25 | measured: how far along a foot is in a step, in the middle of many steps, as numbers in the code; none of the motion itself is in the game | `src/game/afoot.gd` (a step of walking) |

## Collections some of it was taken through

Each thing taken through them is under its own licence, in its own row above.

| Source | Author | Licence | Link | Taken | What was changed | Ships as |
|---|---|---|---|---|---|---|
| “FSD50K: an Open Dataset of Human-Labeled Sound Events” (lossless copies of Freesound recordings; https://arxiv.org/abs/2010.00475) | Eduardo Fonseca; Xavier Favory; Jordi Pons; Frederic Font; Xavier Serra | CC BY 4.0 | https://huggingface.co/datasets/Fhrozen/FSD50k | 2026-11-25 | single recordings taken out of it, see their own rows | `audio/sfx/pop_concrete_01.wav`, `audio/sfx/catch_01.wav`, `audio/sfx/land_light_01.wav`, `audio/sfx/pop_concrete_02.wav`, `audio/sfx/flick_03.wav`, `audio/sfx/land_light_02.wav`, `audio/sfx/pop_concrete_03.wav`, `audio/sfx/land_light_03.wav`, `audio/sfx/pop_concrete_04.wav`, `audio/sfx/catch_05.wav`, `audio/sfx/catch_10.wav`, `audio/sfx/land_light_04.wav`, `audio/sfx/pop_concrete_06.wav`, `audio/sfx/flick_02.wav`, `audio/sfx/catch_04.wav`, `audio/sfx/land_light_05.wav`, `audio/sfx/pop_concrete_07.wav`, `audio/sfx/land_light_07.wav`, `audio/sfx/pop_wood_01.wav`, `audio/sfx/land_wood_05.wav`, `audio/sfx/pop_wood_02.wav`, `audio/sfx/land_wood_01.wav`, `audio/sfx/land_wood_02.wav`, `audio/sfx/land_wood_03.wav`, `audio/sfx/land_wood_04.wav`, `audio/sfx/roll_wood_04.wav`, `audio/sfx/tick_95.wav`, `audio/sfx/tick_96.wav`, `audio/sfx/tick_97.wav`, `audio/sfx/tick_98.wav`, `audio/sfx/tick_99.wav`, `audio/sfx/tick_100.wav`, `audio/sfx/tick_101.wav`, `audio/sfx/flick_05.wav`, `audio/sfx/flick_06.wav`, `audio/sfx/land_sketchy_02.wav`, `audio/sfx/land_light_06.wav`, `audio/sfx/land_light_08.wav`, `audio/sfx/land_heavy_04.wav`, `audio/sfx/land_heavy_07.wav`, `audio/sfx/thump_04.wav`, `audio/sfx/thump_07.wav`, `audio/sfx/land_heavy_05.wav`, `audio/sfx/land_heavy_06.wav`, `audio/sfx/thump_05.wav`, `audio/sfx/thump_06.wav`, `audio/sfx/land_sketchy_01.wav`, `audio/sfx/land_sketchy_03.wav`, `audio/sfx/land_sketchy_04.wav`, `audio/sfx/powerslide_07.wav`, `audio/sfx/roll_brick_03.wav`, `audio/sfx/tick_53.wav`, `audio/sfx/tick_54.wav`, `audio/sfx/tick_55.wav`, `audio/sfx/tick_56.wav`, `audio/sfx/tick_57.wav`, `audio/sfx/tick_58.wav`, `audio/sfx/tick_59.wav`, `audio/sfx/grind_concrete_07.wav`, `audio/sfx/slide_metal_01.wav`, `audio/sfx/slide_metal_02.wav`, `audio/sfx/slide_metal_03.wav`, `audio/sfx/slide_metal_04.wav`, `audio/sfx/slide_metal_05.wav`, `audio/sfx/lock_metal_04.wav`, `audio/sfx/lock_metal_05.wav`, `audio/sfx/lock_metal_06.wav`, `audio/sfx/scrape_01.wav`, `audio/sfx/roll_brick_01.wav`, `audio/sfx/roll_brick_02.wav`, `audio/sfx/tick_39.wav`, `audio/sfx/tick_40.wav`, `audio/sfx/tick_41.wav`, `audio/sfx/tick_42.wav`, `audio/sfx/tick_43.wav`, `audio/sfx/tick_44.wav`, `audio/sfx/tick_45.wav`, `audio/sfx/tick_46.wav`, `audio/sfx/tick_47.wav`, `audio/sfx/tick_48.wav`, `audio/sfx/tick_49.wav`, `audio/sfx/tick_50.wav`, `audio/sfx/tick_51.wav`, `audio/sfx/tick_52.wav`, `audio/sfx/scrape_05.wav`, `audio/sfx/coping_clack_04.wav`, `audio/sfx/coping_clack_05.wav`, `audio/sfx/coping_clack_06.wav`, `audio/sfx/coping_clack_07.wav`, `audio/sfx/coping_clack_08.wav`, `audio/sfx/board_tumble_03.wav`, `audio/sfx/board_tumble_04.wav`, `audio/sfx/set_down_10.wav`, `audio/sfx/set_down_05.wav`, `audio/sfx/set_down_06.wav`, `audio/sfx/set_down_07.wav`, `audio/sfx/set_down_08.wav`, `audio/sfx/set_down_09.wav`, `audio/sfx/board_tap_08.wav`, `audio/sfx/board_tap_09.wav`, `audio/sfx/board_tap_10.wav`, `audio/sfx/board_tap_11.wav`, `audio/sfx/cheer_01.wav`, `audio/sfx/cheer_02.wav`, `audio/sfx/cheer_03.wav`, `audio/sfx/cheer_04.wav`, `audio/sfx/ohh_01.wav`, `audio/sfx/ohh_02.wav`, `audio/sfx/ohh_03.wav`, `audio/sfx/ohh_06.wav`, `audio/sfx/ohh_07.wav`, `audio/sfx/ohh_08.wav`, `audio/sfx/roll_metal_01.wav`, `audio/sfx/roll_metal_02.wav`, `audio/sfx/tick_102.wav`, `audio/sfx/tick_103.wav`, `audio/sfx/tick_104.wav`, `audio/sfx/tick_105.wav`, `audio/sfx/tick_106.wav`, `audio/sfx/tick_107.wav`, `audio/sfx/tick_108.wav`, `audio/sfx/murmur_03.wav`, `audio/sfx/splash_01.wav`, `audio/sfx/splash_02.wav`, `audio/sfx/splash_03.wav` |
| “Objaverse 1.0” (mirror of Sketchfab models, each under its author's licence; https://arxiv.org/abs/2212.08051) | Matt Deitke et al. | ODC-By 1.0 | https://huggingface.co/datasets/allenai/objaverse | 2026-11-25 | single models taken out of it, see their own rows | `art/props/props.res`, `art/tex/p_crane_hook_scan_a.res`, `art/tex/p_crane_hook_scan_n.res`, `art/tex/p_grass_dry_patches_a.res`, `art/tex/p_grass_dry_patches_n.res`, `art/tex/p_grass_tufts_dry_a.res`, `art/tex/p_grass_tufts_dry_n.res`, `art/tex/p_street_lamp_iron_a.res`, `art/tex/p_street_lamp_iron_n.res`, `art/tex/trees_far_a.res`, `art/tex/trees_far_n.res`, `char/hero/cloth.bin`, `char/hero/hero.glb`, `char/hero/hero_Beanie_albedo.jpg`, `char/hero/hero_Beanie_normal.png`, `char/hero/hero_Beanie_orm.jpg`, `char/hero/hero_Shoes_albedo.jpg`, `char/hero/hero_Shoes_normal.png`, `char/hero/hero_Shoes_orm.jpg`, `char/hero/hero_bare.scn` |

# Our own work

Made by scripts in `tools/`, or by hand and kept in git.

## Board

| What | Made by | Ships as |
|---|---|---|
| The board's shape: deck, trucks, wheels, bolts | `tools/board/make_board.py`, `tools/art/gd/bare.gd` | `assets/board/board.glb`, `assets/board/board_bare.scn` |
| The board's pictures: grip tape, plies, underside, trucks, wheels, tread (drawn by the script; no photograph in them) | `tools/board/textures.py` | `assets/board/grip.png`, `assets/board/grip_n.png`, `assets/board/grip_orm.png`, `assets/board/ply.png`, `assets/board/tread.png`, `assets/board/truck.png`, `assets/board/truck_orm.png`, `assets/board/under.png`, `assets/board/under_orm.png`, `assets/board/wheel.png` |

## Skater: our own part

| What | Made by | Ships as |
|---|---|---|
| T-shirt, jeans, tab and eyelashes: pattern, drape and pictures | `tools/char/hero` | `char/hero/hero_Tshirt_albedo.jpg`, `char/hero/hero_Tshirt_normal.png`, `char/hero/hero_Tshirt_orm.jpg`, `char/hero/hero_Trousers_albedo.jpg`, `char/hero/hero_Trousers_normal.png`, `char/hero/hero_Trousers_orm.jpg`, `char/hero/hero_Tab_albedo.jpg`, `char/hero/hero_Tab_normal.png`, `char/hero/hero_Tab_orm.jpg`, `char/hero/hero_Lash_albedo.png` |
| Rig, weights, corrective shapes, and the putting together of everything in the model | `tools/char/hero/glb.py` | `char/hero/hero.glb` |
| What the moving cloth has to know about the garments and the body under them | `tools/char/hero/cloth_data.py` | `char/hero/cloth.bin` |

## Motion: our own part

| What | Made by | Ships as |
|---|---|---|
| Cleaning the tracked clips, putting them on the skater, mirroring | `tools/track`, `tools/anim/build_clips.py` | `anim/clips.json` |
| Getting up after a fall, keyed by hand: times and poses read by eye off a skater after a slam (refs/clips/real/raw-mayhem-2021.mp4, 32.7 to 34.9 s, no open licence: see References); nothing of the film is in the game | `tools/anim/build_lunges.py` | `anim/getups.json` |
| Cutting a stride on foot and how he stands, putting them on the skater | `tools/anim/build_run.py` | `anim/run.json` |
| Key poses of the skater | by hand | `anim/poses.json` |
| Bodies of the airs that last and the courses of their free arm: keyed by hand as numbers, drawn as stick figures; from no clip and no film | `tools/anim/big_air_keys.py` | `anim/big_air.json` |

## Place

| What | Made by | Ships as |
|---|---|---|
| What wheels and bodies touch, which edges can be ground, places and their names | `tools/level/build.py`, `tools/level/export.py` | `level/col.bin`, `level/col.json`, `level/edges.json`, `level/meta.json` |
| Buildings, trims, machines, pipes, gratings, letters, ivy stems, river, land and far bank, as meshes (lettering cut from DINish) | `tools/art/geometry.py`, `tools/art/dress.py`, `tools/art/hallfit.py`, `tools/art/lamps.py`, `tools/art/meshkit.py`, `tools/art/windows.py`, `tools/art/ivy.py`, `tools/art/land.py`, `tools/art/wear.py`, `tools/art/bl_text.py`, `tools/art/paintwork.py`, `tools/art/coats.py`, `tools/art/drifts.py`, `tools/art/puddles.py`, `tools/art/plates.py`, `tools/art/tiles.py`, `tools/art/export.py` | `art/world/world.res` |
| Letters, figures and marks painted on the place, as distances to their edges (set in DINish, cut as stencils) | `tools/art/letters.py` | `art/tex/letters.res` |
| Shapes that only cast shadows | `tools/art/casters.py` | `art/world/casters.res` |
| Where the fallen leaves lie | `tools/art/leaves.py` | `art/props/leaves.res` |
| Our shaders as Godot (MIT, see there) translates them for the graphics card, made beforehand by the engine itself | `tools/build/shaders.py` | `art/made/shaders.bin`, `art/made/shaders.json` |
| Which of the skater's own triangles his shadow is drawn with (of his meshes, for which see there) | `tools/art/gd/him.gd` | `art/props/him_shade.res` |
| Where the cards of the far trees stand | `tools/art/export.py` | `art/props/far.res` |
| Spruces, needle by needle; levels of detail and standing places of plants and fittings | `tools/art/spruce.py`, `tools/art/props.py` | `art/props/props.res`, `art/tex/spruce.res` |
| Signs, enamel plates, gauges, frieze, gable and gate lettering (set in DINish) | `tools/art/signs.py`, `tools/art/plates.py` | `art/tex/p_signs_a.res`, `art/tex/p_signs_n.res`, `art/tex/decal_frieze.res`, `art/tex/decal_gable.res`, `art/tex/decal_no.res` |
| Glazed tiles below the copings and round the hall's bowl | `tools/art/tiles.py` | `art/tex/tile_ox_a.res`, `art/tex/tile_ox_n.res`, `art/tex/tile_pool_a.res`, `art/tex/tile_pool_n.res` |
| Marble, mosaic, grime, wheel marks, worn edges, waves (drawn by the script) | `tools/art/textures.py` | `art/tex/marble_a.res`, `art/tex/marble_n.res`, `art/tex/mosaic_a.res`, `art/tex/mosaic_n.res`, `art/tex/grunge.res`, `art/tex/marks.res`, `art/tex/wear_edge.res`, `art/tex/waves_n.res` |
| Light, dirt and moss of the dams beyond the walls | `tools/art/dam.py` | `art/tex/dam_light.res` |

## Light

| What | Made by | Ships as |
|---|---|---|
| What the wet patches mirror, photographed in the game | `tools/art/puddles.py`, `tools/art/gd/mirror.gd` | `art/light/wet.res` |
| What the sun sees of the place (how far it is to the first thing on every ray of it) | `tools/art/gd/sundepth.gd` | `art/light/sun_depth.res` |
| Baked light, masks, irradiance, shafts of light, heights, where people skate | `tools/art/bl_bake.py`, `tools/art/light.py`, `tools/art/masks.py`, `tools/art/probes.py`, `tools/art/shafts.py`, `tools/art/air.py`, `tools/art/traffic.py`, `tools/art/gd/build.gd` | `art/light/height.res`, `art/light/lightmap.res`, `art/light/masks.res`, `art/light/shaft_0.res`, `art/light/shaft_1.res`, `art/light/traffic.res`, `art/light/vol_b.res`, `art/light/vol_g.res`, `art/light/vol_l.res`, `art/light/vol_r.res` |

## Sound: our own part

| What | Made by | Ships as |
|---|---|---|
| The list of sounds: which file is which, its surface and its strength | `tools/audio/build_library.py` | `audio/sfx_manifest.json` |
| The list of rooms | `tools/audio/rooms.py` | `audio/room_manifest.json` |
| The list of songs | `tools/audio/build_music.py` | `audio/music_manifest.json` |
| Mixing desk: buses and their effects | by hand | `audio/bus_layout.tres` |

## Screens

| What | Made by | Ships as |
|---|---|---|
| The plan of the place, drawn from the level and its baked light | `tools/ui/plan_draw.py` | `plan/plan.bin`, `plan/plan.json`, `plan/tone.png` |
| The picture behind the title on a first start, taken with the game's own camera in its own place | `tools/ui/still.py` | `src/ui/still.res` |
| The film of the splash: a moment of one of our own runs, drawn by the game's own engine, without sound | `tools/ui/splash_film.py`, `tools/ui/splash_film.gd` | `src/ui/splash.ogv` |
| Where lamps and signs stand, so that no word lies over one (from the world's own files) | `tools/ui/signs.py` | `plan/signs.json` |
| Lines to find, chosen from those our own program has skated in the place | `tools/ui/lines.py` | `plan/lines.json` |
| The app's icon (drawn by the script) | `tools/ui/icon.py` | `icon/icon.png` |

## Texts

| What | Made by | Ships as |
|---|---|---|
| The page "Sources" in the game, and the licences and notices that come along | `tools/build/sources.py` | `CREDITS.txt`, `LICENSES.txt` |

## Code

1 scenes, 87 scripts, 70 shaders, written for this game; none carries a notice of somebody else's. What was written out again of others in them has rows under Engine and libraries; formulas stand under Methods.

## Methods

Formulas that are nobody's code, and where they are published.

| What | Whose | Link | In |
|---|---|---|---|
| Interleaved gradient noise | Jorge Jimenez (Next Generation Post Processing in Call of Duty: Advanced Warfare, SIGGRAPH 2014) | https://www.iryoku.com/next-generation-post-processing-in-call-of-duty-advanced-warfare/ | `art/shaders/beam.gdshader`, `art/shaders/lens.gdshaderinc`, `art/shaders/shaft.gdshader` |
| L1 fit: light from L0 and L1 that is never black | Geomerics (Graham Hazel, Simplifying Spherical Harmonics for Lighting) | https://community.arm.com/cfs-file/__key/telligent-evolution-components-attachments/01-2066-00-00-00-01-27-70/Simplifying_2D00_Spherical_2D00_Harmonics_2D00_for_2D00_Lighting.pdf | `art/shaders/ambient.gdshaderinc` |
| Integer hash with constants that are in wide use | no author known to us | - | `src/anim/cloth_kernels.gd` |
| One-line noise, fract(sin(dot(p, k)) * 43758.5453), in wide use | no author known to us | - | `art/shaders/cell.gdshader`, `art/shaders/tree.gdshaderinc`, `art/shaders/treecard.gdshader`, `art/shaders/vault.gdshader`, `src/anim/sway.gd` |

# Not in the game

## Tools it was made and tested with

| What | Licence | Link | Used for |
|---|---|---|---|
| Godot editor | MIT | https://godotengine.org/license | building and testing the game |
| Blender 5.3.0, with its Cycles and Open Image Denoise | GPL 3 or later (Open Image Denoise: Apache 2.0) | https://www.blender.org/about/license | shapes, baking of light, cloth, pictures of models |
| MPFB 2.0.18 (MakeHuman for Blender) | GPL 3 or later (its data and what it makes: CC0) | https://extensions.blender.org/add-ons/mpfb/ | the body under the clothes |
| Python 3.11 | PSF License Version 2 | https://docs.python.org/3/license.html | every script in tools/ |
| FFmpeg | GPL 3 or later | https://ffmpeg.org/ | reading films and songs, coding sounds, measuring loudness |
| whisper.cpp | MIT | https://github.com/ggml-org/whisper.cpp | listening for words in songs and speech in recordings |
| llama.cpp | MIT | https://github.com/ggml-org/llama.cpp | running the listening model that was tried and lost |

## Models that measured things

Weights only ran on this Mac; nothing of them ships.

| What | Licence | Link | Used for |
|---|---|---|---|
| RTMW-x 384x288 (OpenMMLab) | Apache 2.0 | https://github.com/open-mmlab/mmpose/tree/main/projects/rtmpose | key points in films of skating |
| RTMPose-x, Halpe 26 (OpenMMLab) | Apache 2.0 | https://github.com/open-mmlab/mmpose/tree/main/projects/rtmpose | key points in films of skating |
| RTMW3D-x | Apache 2.0 | https://huggingface.co/Soykaf/RTMW3D-x | key points in films of skating |
| MotionBERT | Apache 2.0 | https://huggingface.co/walterzhu/MotionBERT | depth of the key points |
| RT-DETRv2 R101 | Apache 2.0 | https://huggingface.co/PekingU/rtdetr_v2_r101vd | finding the rider |
| SAM 2.1, large | Apache 2.0 | https://huggingface.co/facebook/sam2.1-hiera-large | outlines of riders and boards |
| GeoCalib | code Apache 2.0, weights CC BY 4.0 | https://github.com/cvg/GeoCalib | tilt and focal length of the cameras |
| ViTPose++ huge | Apache 2.0 | https://huggingface.co/usyd-community/vitpose-plus-huge | tried for tracking, not kept |
| YOLOX-x (OpenMMLab) | Apache 2.0 | https://github.com/open-mmlab/mmpose/tree/main/projects/rtmpose | tried for tracking, not kept |
| MediaPipe Pose Landmarker, heavy | Apache 2.0 | https://huggingface.co/litert-community/MediaPipe-PoseLandmarker-Heavy | tried for tracking, not kept |
| MoGe-2 ViT-L, normal | MIT | https://huggingface.co/Ruicheng/moge-2-vitl-normal | tried for tracking, not kept |
| SAM 2.1, base plus | Apache 2.0 | https://huggingface.co/facebook/sam2.1-hiera-base-plus | tried for tracking, not kept |
| Whisper large-v3-turbo, as whisper.cpp reads it | MIT | https://huggingface.co/ggerganov/whisper.cpp | listening for words in songs and speech in recordings |
| Audio Spectrogram Transformer, AudioSet (MIT/ast-finetuned-audioset-10-10-0.4593) | BSD 3-Clause | https://huggingface.co/MIT/ast-finetuned-audioset-10-10-0.4593 | listening to sounds |
| CLAP, HTSAT unfused (laion/clap-htsat-unfused) | Apache 2.0 | https://huggingface.co/laion/clap-htsat-unfused | listening to sounds |
| CLAP, larger general (laion/larger_clap_general) | Apache 2.0 | https://huggingface.co/laion/larger_clap_general | listening to sounds |
| Qwen2.5-Omni-7B, Q4_K_M GGUF (ggml-org/Qwen2.5-Omni-7B-GGUF) | Apache 2.0 (its card; tested twice, deleted) | https://huggingface.co/ggml-org/Qwen2.5-Omni-7B-GGUF | listening to sounds |
| Qwen2-Audio-7B-Instruct, Q4_K_M GGUF (mradermacher/Qwen2-Audio-7B-Instruct-GGUF) | Apache 2.0 (tested, not finished, deleted) | https://huggingface.co/mradermacher/Qwen2-Audio-7B-Instruct-GGUF | listening to sounds |
| Gemma 4 E4B and 12B, Q4_0 GGUF (ggml-org/gemma-4-E4B-it-GGUF, ggml-org/gemma-4-12B-it-GGUF) | Apache 2.0 (downloaded, not used, deleted) | https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF | listening to sounds |
| Audiobox Aesthetics (facebook/audiobox-aesthetics) | CC BY 4.0 (Meta; tested, did not pass) | https://huggingface.co/facebook/audiobox-aesthetics | listening to sounds |

## Python packages

| What | Licence | Link |
|---|---|---|
| absl-py 2.5.1 | Apache-2.0 | https://github.com/abseil/abseil-py |
| accelerate 1.16.0 | Apache Software License | https://github.com/huggingface/accelerate |
| annotated-doc 0.0.7 | MIT | https://github.com/fastapi/annotated-doc |
| annotated-types 0.8.0 | MIT | https://github.com/annotated-types/annotated-types |
| anyio 4.16.0 | MIT | https://github.com/agronholm/anyio |
| audioread 3.1.0 | MIT | https://github.com/beetbox/audioread |
| certifi 2026.11.20 | Mozilla Public License 2.0 (MPL 2.0) | https://github.com/certifi/python-certifi |
| cffi 2.1.1 | MIT-0 | https://github.com/python-cffi/cffi |
| charset-normalizer 3.5.3 | MIT | https://charset-normalizer.readthedocs.io/ |
| click 8.5.1 | BSD-3-Clause | https://github.com/pallets/click/ |
| cloudpickle 3.1.3 | BSD-3-Clause | https://github.com/cloudpipe/cloudpickle |
| contourpy 1.3.3 | BSD License | https://github.com/contourpy/contourpy |
| cycler 0.12.1 | BSD License | https://matplotlib.org/cycler/ |
| decorator 5.3.2 | BSD-2-Clause | https://github.com/micheles/decorator |
| einops 0.8.2 | MIT License | https://github.com/arogozhnikov/einops |
| filelock 4.3.1 | MIT | https://github.com/tox-dev/filelock |
| flatbuffers 25.12.19 | Apache Software License | https://github.com/google/flatbuffers |
| fonttools 4.68.0 | MIT | http://github.com/fonttools/fonttools |
| fsspec 2026.9.0 | BSD-3-Clause | https://github.com/fsspec/filesystem_spec |
| geocalib 1.0 | Apache Software License | https://github.com/cvg/GeoCalib |
| h11 0.16.0 | MIT License | https://github.com/python-hyper/h11 |
| hf-xet 1.8.0 | Apache-2.0 | https://github.com/huggingface/xet-core |
| httpcore2 2.16.2 | BSD-3-Clause | https://github.com/pydantic/httpx2 |
| httpx2 2.16.2 | BSD-3-Clause | https://github.com/pydantic/httpx2 |
| huggingface_hub 2.4.0 | Apache Software License | https://github.com/huggingface/huggingface_hub |
| idna 3.20 | BSD-3-Clause | https://github.com/kjd/idna |
| ImageIO 2.38.2 | BSD-2-Clause | https://github.com/imageio/imageio |
| imageio-ffmpeg 0.8.1 | BSD License | https://github.com/imageio/imageio-ffmpeg |
| iniconfig 2.3.1 | MIT | https://github.com/pytest-dev/iniconfig |
| Jinja2 3.1.6 | BSD License | https://github.com/pallets/jinja/ |
| joblib 1.6.0 | BSD-3-Clause | https://joblib.readthedocs.io |
| kiwisolver 1.5.1 | BSD License | https://github.com/nucleic/kiwi |
| kornia 0.9.2 | Apache Software License | https://www.kornia.org/ |
| kornia_rs 0.2.0 | Apache Software License | http://www.kornia.org |
| lazy-loader 0.6 | BSD-3-Clause | https://scientific-python.org/specs/spec-0001/ |
| librosa 0.11.0 | ISC License (ISCL) | https://github.com/librosa/librosa |
| llvmlite 0.50.0 | BSD-2-Clause AND Apache-2.0 WITH LLVM-exception | https://github.com/numba/llvmlite |
| markdown-it-py 4.3.0 | MIT License | https://github.com/executablebooks/markdown-it-py |
| MarkupSafe 3.0.4 | BSD-3-Clause | https://github.com/pallets/markupsafe/ |
| matplotlib 3.11.2 | Python Software Foundation License | https://matplotlib.org |
| mdurl 0.1.2 | MIT License | https://github.com/executablebooks/mdurl |
| mediapipe 1.2.3 | Apache Software License | https://github.com/google/mediapipe |
| mpmath 1.3.0 | BSD License | https://github.com/fredrik-johansson/mpmath |
| msgpack 1.2.4 | Apache-2.0 | https://msgpack.org/ |
| narwhals 2.29.0 | MIT | https://github.com/narwhals-dev/narwhals |
| networkx 3.6.1 | BSD-3-Clause | https://networkx.org/ |
| numba 0.68.1 | BSD License | https://numba.pydata.org |
| numpy 2.4.6 | BSD-3-Clause AND 0BSD AND MIT AND Zlib AND CC0-1.0 | https://numpy.org |
| onnxruntime 1.32.0 | MIT License | https://onnxruntime.ai |
| opencv-contrib-python 5.1.0.95 | Apache Software License | https://github.com/opencv/opencv-python |
| opencv-python 5.1.0.95 | Apache Software License | https://github.com/opencv/opencv-python |
| opencv-python-headless 5.1.0.95 | Apache Software License | https://github.com/opencv/opencv-python |
| packaging 26.4 | Apache-2.0 OR BSD-2-Clause | https://github.com/pypa/packaging |
| pandas 3.1.1 | BSD-3-Clause | https://pandas.pydata.org |
| pillow 13.0.0 | MIT-CMU | https://python-pillow.org |
| platformdirs 4.14.8 | MIT | https://github.com/tox-dev/platformdirs |
| pluggy 1.7.0 | MIT License | https://github.com/pytest-dev/pluggy |
| pooch 1.9.0 | BSD-3-Clause | https://github.com/fatiando/pooch |
| protobuf 7.36.2 | 3-Clause BSD License | https://developers.google.com/protocol-buffers/ |
| psutil 7.2.2 | BSD-3-Clause | https://github.com/giampaolo/psutil |
| pyarrow 26.0.1 | Apache-2.0 | https://arrow.apache.org/ |
| pycparser 3.12 | BSD-3-Clause | https://github.com/eliben/pycparser |
| pydantic 2.14.4 | MIT | https://github.com/pydantic/pydantic |
| pydantic_core 2.50.5 | MIT | https://github.com/pydantic |
| Pygments 2.21.0 | BSD-2-Clause | https://pygments.org |
| pyloudnorm 0.2.0 | MIT | https://github.com/csteinmetz1/pyloudnorm |
| pyparsing 3.3.3 | MIT | https://github.com/pyparsing/pyparsing/ |
| pytest 9.2.0 | MIT | https://docs.pytest.org/en/latest/ |
| python-dateutil 4.0.0 | BSD-3-Clause | https://github.com/dateutil/dateutil |
| PyYAML 6.0.4 | MIT License | https://github.com/yaml/pyyaml |
| regex 2026.11.23 | Apache-2.0 AND CNRI-Python | https://github.com/mrabarnett/mrab-regex |
| requests 2.34.2 | Apache Software License | https://github.com/psf/requests |
| rich 15.0.0 | MIT License | https://github.com/Textualize/rich |
| rtmlib 0.0.16 | Apache License 2.0 | https://github.com/Tau-J/rtmlib |
| safetensors 0.8.0 | Apache Software License | https://github.com/huggingface/safetensors |
| scikit-learn 1.9.1 | BSD-3-Clause | https://scikit-learn.org |
| scipy 1.17.1 | BSD License | https://scipy.org/ |
| sentencepiece 0.2.3 | Apache-2.0 | https://github.com/google/sentencepiece |
| setuptools 84.2.1 | MIT | https://github.com/pypa/setuptools |
| shellingham 1.5.4 | ISC License (ISCL) | https://github.com/sarugaku/shellingham |
| sounddevice 0.5.6 | MIT | https://github.com/spatialaudio/python-sounddevice/ |
| soundfile 0.14.0 | BSD License | https://github.com/bastibe/python-soundfile |
| soxr 1.1.0 | LGPL-2.1-or-later | https://github.com/dofuuz/python-soxr |
| sympy 1.14.0 | BSD License | https://github.com/sympy/sympy |
| threadpoolctl 3.8.0 | BSD-3-Clause | https://github.com/joblib/threadpoolctl |
| tokenizers 0.23.3 | Apache Software License | https://github.com/huggingface/tokenizers |
| torch 2.15.0 | Apache-2.0 AND Apache-2.0 WITH LLVM-exception AND BSD-2-Clause AND BSD-3-Clause AND BSL-1.0 AND ISC AND MIT AND Zlib | https://pytorch.org |
| torchaudio 2.11.1 | BSD License | https://github.com/pytorch/audio |
| torchvision 0.29.2 | BSD | https://github.com/pytorch/vision |
| tqdm 4.70.1 | MPL-2.0 AND MIT | https://tqdm.github.io |
| transformers 5.24.1 | Apache 2.0 License | https://github.com/huggingface/transformers |
| trimesh 5.2.2 | MIT License | https://github.com/mikedh/trimesh |
| truststore 0.10.5 | MIT | https://github.com/sethmlarson/truststore |
| typer 0.29.2 | MIT | https://github.com/fastapi/typer |
| typing-inspection 0.4.5 | MIT | https://github.com/pydantic/typing-inspection |
| typing_extensions 4.16.0 | PSF-2.0 | https://github.com/python/typing_extensions |
| tzdata 2026.6 | Apache-2.0 | https://github.com/python/tzdata |
| urllib3 2.8.0 | MIT | https://urllib3.readthedocs.io |

## Motion and models looked at and kept aside

`research/sources_assets.md`, `research/sources_characters.md`, `research/mocap.md` and `research/sources_sound.md` list every other download in `assets_src/` with its licence. None of it ships.

## References

Looked at, measured or compared with. Nothing of them ships: `test_sources.py` compares every shipped file with every file in `refs/`.

| Photograph | What it shows | Author | Licence | Link |
|---|---|---|---|---|
| `refs/01.jpg` "Brooklyn banks (3780954682)" | The brick banks under the Brooklyn Bridge, New York | zombieite | CC BY 2.0 | https://commons.wikimedia.org/wiki/File:Brooklyn_banks_(3780954682).jpg |
| `refs/02.jpg` "Skateboarder at Brooklyn Banks (4102229227)" | A skater at the Brooklyn Banks | Rasmus Zwickson | CC BY 2.0 | https://commons.wikimedia.org/wiki/File:Skateboarder_at_Brooklyn_Banks_(4102229227).jpg |
| `refs/03.jpg` "Modern Quartet - Southbank skatepark" | The Southbank undercroft, London | Garry Knight | CC BY-SA 2.0 | https://commons.wikimedia.org/wiki/File:Modern_Quartet_-_Southbank_skatepark,_Southbank_Centre,_2011-03-25_(photo_by_Garry_Knight).jpg |
| `refs/04.jpg` "BurnsideSkatePark" | Burnside, the skater-built park under a bridge in Portland | Cacophony | CC BY 2.5 | https://commons.wikimedia.org/wiki/File:BurnsideSkatePark.jpg |
| `refs/05.jpg` "Boardslide in an orange shirt at Far Rockaway Skatepark - 2019" | A boardslide down a rail, Far Rockaway | Wil540 art | CC BY-SA 4.0 | https://commons.wikimedia.org/wiki/File:Boardslide_in_an_orange_shirt_at_Far_Rockaway_Skatepark_-_2019.jpg |
| `refs/06.jpg` "Bump Bump Bump" | Street skating | Peter Kaminski | CC BY 2.0 | https://commons.wikimedia.org/wiki/File:Bump_Bump_Bump_-_Flickr_-_Peter_Kaminski.jpg |
| `refs/07.jpg` "Upper Brooklyn Banks in 2023" | The upper Brooklyn Banks | Waterfelt | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Upper_Brooklyn_Banks_in_2023.jpg |
| `refs/08.jpg` "The South Bank, London - Queen Elizabeth Hall - Undercroft graffiti" | The painted walls of the Southbank undercroft | Elliott Brown | CC BY-SA 2.0 | https://commons.wikimedia.org/wiki/File:The_South_Bank,_London_-_Queen_Elizabeth_Hall_-_Undercroft_graffiti.jpg |

Films and games that were measured or compared with (`refs/clips/README.md`):

| Film for study | What it is | Source and licence |
|---|---|---|
| `refs/clips/games/session-trailer.webm` | Session: Skate Sim update trailer, captions over it | Internet Archive `youtube-DO7A_pyWRdw`, whole. No open licence confirmed |
| `refs/clips/games/skate3-x360-360p.mp4` | Skate 3. Only 360p: use for movement and timing, not looks | Internet Archive `skate-3-xbox-360-pal-gameplay-full-game-longplay-recorded-by-you-tube-with-4-k-60-fps`, 12:00-15:00. No open licence confirmed |
| `refs/clips/games/skater-xl-clip.mp4` | Skater XL replay, 8 s | Internet Archive `skater-xl-2021.11.20-19.47.39.08`, whole. No open licence confirmed |
| `refs/clips/games/skater-xl-trailer.mp4` | Skater XL official trailer | Internet Archive `skater-xl-official-gameplay-trailer`, whole. No open licence confirmed |
| `refs/clips/games/thps12-pc-a.mp4` | THPS 1+2 gameplay, warehouse and school; some menus | Internet Archive `PC_Longplay_Tony_Hawks_Pro_Skater_1_2v2`, 4:00-6:30. No open licence confirmed |
| `refs/clips/games/thps12-pc-b.mp4` | THPS 1+2 gameplay, The Hangar; some menus | Internet Archive `PC_Longplay_Tony_Hawks_Pro_Skater_1_2v2`, 40:00-42:30. No open licence confirmed |
| `refs/clips/games/thps2-ps1.mp4` | THPS 2, PlayStation; first minute or so is menus | Internet Archive `PSX_Longplay_357_Tony_Hawks_Pro_Skater_2`, 6:00-9:00. No open licence confirmed |
| `refs/clips/games/thps34-pc-a.mp4` | THPS 3+4 gameplay | Internet Archive `pc-longplay-tony-hawks-pro-skater-3-4`, 10:00-12:30. No open licence confirmed |
| `refs/clips/games/thps34-pc-b.mp4` | THPS 3+4 gameplay, includes Kona | Internet Archive `pc-longplay-tony-hawks-pro-skater-3-4`, 1:30:00-1:32:30. No open licence confirmed |
| `refs/clips/games/thps34-pc-c.mp4` | THPS 3+4 gameplay | Internet Archive `pc-longplay-tony-hawks-pro-skater-3-4`, 2:50:00-2:52:30. No open licence confirmed |
| `refs/clips/games/thrasher-ps1.mp4` | Thrasher: Skate and Destroy; half is menus | Internet Archive `PSX_Longplay_Thrasher_Skate_and_Destroy`, 8:00-10:00. No open licence confirmed |
| `refs/clips/real/commons-day-of-town-0096.webm` | Day of the Town (2017-09-09) - Skateboarding - 0096 | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0096.webm), Zelio007, CC BY-SA 4.0 |
| `refs/clips/real/commons-fredrik-andersson.webm` | Fredrik Andersson by Zebastian Cassel | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Fredrik_Andersson_by_Zebastian_Cassel.webm), Zeb.CK, CC BY 3.0 |
| `refs/clips/real/commons-tokyo-2023-b.webm` | Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 09322-09370 video | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09322-09370_video.webm), RuinDig/Yuki Uchida, CC BY 4.0 |
| `refs/clips/real/nyjah-worlds-2023-final.mp4` | 2023 world championship final. Nyjah Huston roughly 0:55-1:50; crowd and commentary | Internet Archive `live-street-skateboarding-world-champs-finals-road-to-paris-2024-1080p-30fps-h-264-128kbit-aac`, 2:39:00-2:41:50. No open licence confirmed |
| `refs/clips/real/prod-me-myself-and-i-360p.mp4` | Paul Rodriguez, Me Myself & I. Style reference, music over it | Internet Archive `plan-b-paul-rodriguez-me-myself-i-2010`, whole. No open licence confirmed |
| `refs/clips/real/raw-element-spain-2008.mp4` | Raw Spanish street footage, rails and ledges | Internet Archive `element-visca-spain-tour-raw-footage-2008`, 3:00-6:20. No open licence confirmed |
| `refs/clips/real/raw-hi8-late90s-a.mp4` | Unedited late-90s street footage, fisheye follow filming | Internet Archive `oldhi8footage1`, 2:00-6:00. No open licence confirmed |
| `refs/clips/real/raw-hi8-late90s-b.mp4` | Unedited late-90s street footage, brick and ledges, bails | Internet Archive `hi8footage2`, 5:00-9:00. No open licence confirmed |
| `refs/clips/real/raw-mayhem-2021.mp4` | Raw bowl and street footage, slams | Internet Archive `independent-x-toy-machine-raw-mayhem-2021`, 2:00-5:20. No open licence confirmed |
| `refs/clips/real/thps12-menu-real-skate-films.mp4` | REAL skating films shown inside THPS 1+2. Not gameplay | Internet Archive `PC_Longplay_Tony_Hawks_Pro_Skater_1_2v2`, 1:20:00-1:22:30. No open licence confirmed |

Openly licensed films that were tracked, or collected to be, and are not in the game (`research/track/open_sources.json`):

| Film | Author | Licence | Link | Taken |
|---|---|---|---|---|
| Backsideflip.gif | Computer0001 | CC0 1.0 | https://commons.wikimedia.org/wiki/File:Backsideflip.gif | 2026-11-25 |
| Baker 3-Not. | Half Infamous | CC BY-SA 2.5 (share-alike) | https://archive.org/details/HalfInfamousBaker3Not | 2026-11-25 |
| 2025 03 15 Inaug Skatepark Belfort | Thomas Bresson | CC BY 4.0 | https://archive.org/details/2025-03-15-inaug-skatepark-belfort | 2026-11-25 |
| BR4 PROMO | (no creator given; see the item page) | CC BY 3.0 | https://archive.org/details/theotherbrcBR4PROMO | 2026-11-25 |
| BRC - Go Film Skate Day | (no creator given; see the item page) | CC BY 3.0 | https://archive.org/details/BRCGoFilmSkateDay | 2026-11-25 |
| Re-Bruce | (no creator given; see the item page) | CC BY 2.5 | https://archive.org/details/ReBruce | 2026-11-25 |
| trial skate colour correction | (no creator given; see the item page) | CC BY 3.0 | https://archive.org/details/trialskatecolourcorrection | 2026-11-25 |
| Cruiser Board, Santaharjuntie 38, Tampere, in April 27, 2018.webm | Mikael Maffei | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Cruiser_Board,_Santaharjuntie_38,_Tampere,_in_April_27,_2018.webm | 2026-11-25 |
| Day of the Town (2017-09-09) - Skateboarding - 0022.webm | Zelio007 | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0022.webm | 2026-11-25 |
| Dusters Endless Summer cruiser.gif | Karldmartini | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Dusters_Endless_Summer_cruiser.gif | 2026-11-25 |
| Gurl skater.webm | slappycuppycakes | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Gurl_skater.webm | 2026-11-25 |
| My pulling off my highest ollie | Samuel Walton | CC BY-SA 2.5 (share-alike) | https://archive.org/details/SamuelWaltonMypullingoffmyhighestollie | 2026-11-25 |
| Hippy Flip on arms.webm | BoarderleinTV | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Hippy_Flip_on_arms.webm | 2026-11-25 |
| Ilosaarirock Skateboarding Competition- Slalom.webm | Antti Makkonen | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Ilosaarirock_Skateboarding_Competition-_Slalom.webm | 2026-11-25 |
| Thomas Dreschler - Jacky Wacky Flip.gif | Benutzer:Gnarkill1988 | Public domain | https://commons.wikimedia.org/wiki/File:Thomas_Dreschler_-_Jacky_Wacky_Flip.gif | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 010.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_010.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 040.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_040.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 060.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_060.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 070.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_070.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 080.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_080.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 090.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_090.webm | 2026-11-25 |
| Skateboarding at Mexico City - Flip - 120a.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_120a.webm | 2026-11-25 |
| Skateboarding at Mexico City - Ollie - 030.webm | Jarek Tuszyński | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Ollie_-_030.webm | 2026-11-25 |
| Ollie over rail, by Mark Donoher.ogv | Mark Donoher | CC BY 2.0 | https://commons.wikimedia.org/wiki/File:Ollie_over_rail,_by_Mark_Donoher.ogv | 2026-11-25 |
| Personas patinando en PARCUR.webm | ProtoplasmaKid | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Personas_patinando_en_PARCUR.webm | 2026-11-25 |
| Paris en skateboard électrique - Vimeo.webm | Evolve Skateboards France | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:Paris_en_skateboard_%C3%A9lectrique_-_Vimeo.webm | 2026-11-25 |
| Eerste Nederlandse skateboardbaan geopend-32750.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl (share-alike) | https://commons.wikimedia.org/wiki/File:Eerste_Nederlandse_skateboardbaan_geopend-32750.ogv | 2026-11-25 |
| Skateboard-wedstrijden-527161.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl (share-alike) | https://commons.wikimedia.org/wiki/File:Skateboard-wedstrijden-527161.ogv | 2026-11-25 |
| Skateboardwedstrijden Weeknummer 80-21 - Open Beelden - 55958.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl (share-alike) | https://commons.wikimedia.org/wiki/File:Skateboardwedstrijden_Weeknummer_80-21_-_Open_Beelden_-_55958.ogv | 2026-11-25 |
| Riding the board.gif | Wouterdutoit | CC BY-SA 4.0 (share-alike) | https://commons.wikimedia.org/wiki/File:Riding_the_board.gif | 2026-11-25 |
| A day skating at Scion Skate Park in Lewisville, Texas.ogv | Youtube user Thatkidwhofilms | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:A_day_skating_at_Scion_Skate_Park_in_Lewisville,_Texas.ogv | 2026-11-25 |
| Skate la paz.webm | Jail ibañez | CC BY 4.0 | https://commons.wikimedia.org/wiki/File:Skate_la_paz.webm | 2026-11-25 |
| Skate-Park-Practice.gif | Casanovan | Public domain | https://commons.wikimedia.org/wiki/File:Skate-Park-Practice.gif | 2026-11-25 |
| Skate Pilipinas’ National Park Competition - 24 August 2024.webm | Philippine Government - Radio Television Malacañang | Public domain | https://commons.wikimedia.org/wiki/File:Skate_Pilipinas%E2%80%99_National_Park_Competition_-_24_August_2024.webm | 2026-11-25 |
| Spot laneta | pol penas | CC BY 2.5 | https://archive.org/details/polpenasSpotlaneta | 2026-11-25 |
| A Weekend In Oregon.webm | Salomon Snowboards | CC BY 3.0 | https://commons.wikimedia.org/wiki/File:A_Weekend_In_Oregon.webm | 2026-11-25 |

`refs/clips/style-notes` are notes on how films are skated and shot, by a model (gemini-4-hydrogen, an online service) that was asked to watch them. No film was kept:

- `giraud-macba-hardflip-raw.md`: https://www.youtube.com/watch?v=OfRdB9451fE
- `giraud-week-in-lyon.md`: https://www.youtube.com/watch?v=splKGHDNqFg
- `nyjah-rough-cut-raw.md`: https://www.youtube.com/watch?v=nT1ro4zJqf0
- `prod-me-myself-and-i.md`: https://www.youtube.com/watch?v=ZGCujOAR-bQ
