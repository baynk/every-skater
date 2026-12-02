# Music

18 tracks by working musicians, in `assets_src/music/<artist>-<title>/` (0.31 GB), each with a `manifest.json` (licence, source pages, checksum, measurements, credit line). All are recordings published between 2010 and 2016, years before music generators; the source pages of 16 also state that the track is not AI generated and those of the other 2 do not say. Nothing was taken under an NC or ND licence.

**Nobody has listened to these.** There is no ear in this process. The ranking rests on what the musicians and the source pages say (genre tags, biographies, album notes), on a local instrument tagger (AST, AudioSet), on measured loudness, dynamics and tempo, and on a local word screen (whisper large-v3-turbo) for explicit language. Play the first three minutes of each before cutting anything to it. Pictures of every track (waveform and mel spectrogram on one time scale): `research/asset_sheets/music_1.jpg`, `music_2.jpg`.

**Licence check.** Grade A: the artist's own page, or the artist's own words on the source page, gives a CC licence that allows a game and a video, and nothing I read contradicts it (where two versions of the same licence are given, the older one is recorded or noted). Grade B: the licence is stated on the Free Music Archive page and its archive.org mirror, but the artist's own page is gone, unreachable, set to all rights reserved (that site's default), or shows a different licence. A CC licence cannot be withdrawn from copies already out, but write to the B artists before anything is published. BY needs the credit line on screen or in the credits.

**BY-SA and video: read this before cutting a trailer.** The licence text of BY-SA 4.0 says that where the material is music, adapted material "is always produced where the Licensed Material is synched in timed relation with a moving image", and BY-SA 3.0 says the same; adapted material must then be shared under BY-SA. So a skate video or trailer cut to a BY-SA track has to be released under BY-SA itself. A game that plays the track as its radio is not synched to picture in that sense, but I am not a lawyer, and a captured clip with the track in it is. If the videos should stay all rights reserved, cut them only to the BY tracks: 1, 3, 7, 8, 11, 12, 16, 17, 18. The BY-SA tracks are 2, 4, 5, 6, 9, 10, 13, 14, 15.


## Shortlist, ranked

| # | Feel | Artist | Title | Length | Tempo | LUFS-I | Loudness range | Peak to loudness | Voice | Licence | Licence check | Gain to -16 LUFS |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | title, hazy and melancholic | Fog Lake | erik | 2:50 | 76 | -11.2 | 4.9 | 11.5 | hazy voice, English, clean | BY 4.0 | A | -4.8 dB |
| 2 | mid-tempo indie rock | Lorenzo's Music | We All Fall Down | 3:50 | 129 | -8.6 | 6.6 | 9.2 | male voice, English, clean | BY-SA 3.0 | A | -7.4 dB |
| 3 | garage rock, instrumental | voyageurs | WILD SISTERS | 4:28 | 81 | -14.0 | 3.5 | 13.9 | none found | BY 3.0 | B | -2.0 dB |
| 4 | psych-indie, sung in Spanish | Fotos del Otoño | Carreteras | 3:28 | 123 | -11.5 | 4.7 | 11.7 | voice, Spanish, clean | BY-SA 4.0 | B | -4.5 dB |
| 5 | indie rock with live drums | Luno | Here He Comes | 3:44 | 118 | -11.6 | 6.1 | 12.2 | voice, English, clean | BY-SA 4.0 | B | -4.4 dB |
| 6 | post-punk revival, garage | Yellow Cop | Run Run | 3:53 | 144 | -11.6 | 5.0 | 11.7 | voice, English, clean | BY-SA 4.0 | A | -4.4 dB |
| 7 | post-punk, bass-led | Salmo | Kaos o MoMa | 4:41 | 136 | -14.6 | 6.0 | 10.5 | spoken French in places | BY 4.0 | A | -1.4 dB |
| 8 | jazz-rock, live drums | Salmo | Rumeur sous la cascade ... nuée de gammares | 3:49 | 123 | -14.0 | 5.9 | 13.7 | none found | BY 4.0 | B | -2.0 dB |
| 9 | noise rock, hardcore-adjacent | Tyranny is Tyranny | Kabuki Snuff Theater | 4:03 | 144 | -11.5 | 5.3 | 13.4 | shouted English, clean | BY-SA 4.0 | A | -4.5 dB |
| 10 | hardcore punk | Angstbreaker | 2/3 Straight Edge | 3:02 | 108 | -9.2 | 5.5 | 9.2 | shouted English, clean | BY-SA 4.0 | A | -6.8 dB |
| 11 | garage punk | The Crypts! | Marie Curie | 2:39 | 172 | -11.5 | 4.2 | 11.3 | voice, English, clean | BY 4.0 | B | -4.5 dB |
| 12 | jazz-funk, live drums | Square People | Write it Down | 3:10 | 144 | -11.4 | 5.0 | 11.4 | none found | BY 4.0 | A | -4.6 dB |
| 13 | jazz-funk, live drums | Quantum Jazz | Orbiting A Distant Planet | 4:29 | 108 | -16.5 | 3.6 | 20.2 | none (instrumental) | BY-SA 4.0 | A | +0.5 dB |
| 14 | jazz-funk, live drums | Milton Arias Trio | 10 Cuadras | 4:44 | 96 | -12.4 | 6.5 | 12.8 | none (instrumental) | BY-SA 4.0 | A | -3.6 dB |
| 15 | soul-jazz, organ | The Good Lawdz | One For Brownie | 4:36 | 108 | -16.8 | 11.7 | 15.2 | none (instrumental) | BY-SA 4.0 | A | +0.8 dB |
| 16 | dusty instrumental hip-hop | Broke For Free | My Always Mood | 3:09 | 144 | -11.4 | 4.2 | 13.2 | none (instrumental) | BY 3.0 | A | -4.6 dB |
| 17 | dusty instrumental hip-hop | C. Scott | Enjoyable to Know | 3:27 | 86 | -11.9 | 9.0 | 11.6 | none (instrumental) | BY 3.0 | B | -4.1 dB |
| 18 | title, sparse piano | Unheard Music Concepts | The Days Go Slow | 2:34 | 89 | -19.0 | 6.1 | 16.4 | none (instrumental) | BY 4.0 | A | +3.0 dB |

How it was measured (rerun: `music_finalise.py measure`, then `manifest`): LUFS-I, loudness range and true peak with ffmpeg ebur128; peak to loudness is true peak minus LUFS; tempo with librosa on the percussive part, which can report double or half (81 may be 162; 144 may be 72). Word screen: whisper.cpp with ggml-large-v3-turbo-q5_0.bin (https://huggingface.co/ggerganov/whisper.cpp, SHA-256 394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2; deleted afterwards to save space). Instrument tags: the AST model the sound team already uses (`tools/audio/models.py`). Lyrics of 1, 2, 5, 6 and 9 were read on the artists' own pages; 10 and 11 rest on the word screen alone, which is weak on shouting. No track was resampled, trimmed or normalised.

## Track by track

### 1. Fog Lake, "erik" (title, hazy and melancholic)

Title screen. A one-man lo-fi project from Newfoundland; the source tags are folk, lo-fi, rock and ambient. The tagger hears guitar and ambience and no drums, with almost nothing above 7 kHz, so it sits under wind and water without fighting wheels. It is slow and dark but not sparse: a steady hazy wash at one level. Number 18 is the sparse one. The master is loud, so take it down about 6 dB.

- File: `assets_src/music/fog-lake-erik/fog-lake-erik.flac` (FLAC 48.0 kHz, 31.0 MB), from lossless free download from https://foglake.bandcamp.com/track/erik-2 (bandcamp_free.py)
- Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), check grade A
- Pages read: https://foglake.bandcamp.com/track/erik-2 carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:15); https://freemusicarchive.org/music/Fog_Lake/Virgo_indigo/Fog_Lake_-_virgo_indigo_-_erik_CC-BY carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:31)
- Source says: genres Folk Lo-fi Rock Ambient, released February 4, 2014, AI generated: No; Free Music Archive plays 6.7K, downloads 1.6K
- Who plays: a one-man band (Free Music Archive biography)
- Voice: a voice far back in the mix, too faint for the word screen; the lyric is printed on the artist's page (a long way home, time as a slow game) and is clean
- Measured: 2:50, tempo estimate 76 BPM, -11.2 LUFS integrated, loudness range 4.9 LU, peak to loudness 11.5 dB, true peak 0.3 dBTP, clipped samples 133 per million, 99.95% of the energy below 7.1 kHz, left and right correlate 0.826 (1.000 is mono)
- Edit notes: one level from start to about 2:37, then it thins out; a click near 2:46
- Credit line: "erik" by Fog Lake, from virgo indigo (2014), CC BY 4.0, https://foglake.bandcamp.com/track/erik-2
- Caution: The master touches full scale (see clipped samples): turn it down before encoding. The voice sits far back, and the artist prints the lyric on the track page.

### 2. Lorenzo's Music, "We All Fall Down" (mid-tempo indie rock)

First line of the run. A blues-rock and indie-rock band, guitars and bass forward, steady mid-tempo. The refrain is that we all fall down, with getting up as the open question, which is the whole game.

- File: `assets_src/music/lorenzos-music-we-all-fall-down/lorenzos-music-we-all-fall-down.mp3` (MP3 320 kbit/s, 9.4 MB), from https://archive.org/download/Just_Had_To_Let_You_Know-9910/Lorenzos_Music_-_03_-_We_All_Fall_Down.mp3 (archive.org mirror of the Free Music Archive, track 52930)
- Licence: CC BY-SA 3.0 (4.0 on Bandcamp) (https://creativecommons.org/licenses/by-sa/3.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Lorenzos_Music/Just_Had_To_Let_You_Know/Lorenzos_Music_-_Just_Had_To_Let_You_Know_-_03_We_All_Fall_Down carries https://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:31); https://lorenzosmusic.bandcamp.com/album/just-had-to-let-you-know carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:15); https://archive.org/details/Just_Had_To_Let_You_Know-9910 carries http://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:17)
- Source says: genres Blues Rock Indie-Rock, released Aug 25, 2011, AI generated: No; Free Music Archive plays 16.5K, downloads 14.6K
- Who plays: a band from Madison, Wisconsin; the track page credits Mark Whitcomb, Tom Ray, Cliff Hammer and Scott Beardsley (Bandcamp)
- Voice: sung in English; the lyric is printed on the band's page and is clean
- Measured: 3:50, tempo estimate 129 BPM, -8.6 LUFS integrated, loudness range 6.6 LU, peak to loudness 9.2 dB, true peak 0.6 dBTP, clipped samples 40 per million, 99.95% of the energy below 13.3 kHz, left and right correlate 0.796 (1.000 is mono)
- Edit notes: builds in three steps (0:08, 0:19, 0:31); last hit at 3:20, then a long tail
- Credit line: "We All Fall Down" by Lorenzo's Music, from Just Had To Let You Know (2011), CC BY-SA 3.0, https://freemusicarchive.org/music/Lorenzos_Music/Just_Had_To_Let_You_Know/Lorenzos_Music_-_Just_Had_To_Let_You_Know_-_03_We_All_Fall_Down
- Caution: Loud master with some limiting; level it to the others.

### 3. voyageurs, "WILD SISTERS" (garage rock, instrumental)

Garage rock with no singing found, real drum kit and guitar strong in the tagger, wide dynamics (it breathes about 14 dB between average and peak). The easiest of the rock tracks to cut under skating because there is nothing to talk over. The band calls itself garage, acid, drone and psych.

- File: `assets_src/music/voyageurs-wild-sisters/voyageurs-wild-sisters.mp3` (MP3 320 kbit/s, 11.1 MB), from https://archive.org/download/TRIGRAMS-8365/voyageurs_-_04_-_WILD_SISTERS.mp3 (archive.org mirror of the Free Music Archive, track 42776)
- Licence: CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/), check grade B
- Pages read: https://freemusicarchive.org/music/voyageurs/TRIGRAMS/VOYAGEURS_-_TRIGRAMS_-_04_WILD_SISTERS carries https://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:31); https://archive.org/details/TRIGRAMS-8365 carries http://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:17)
- Source says: genres Garage, released Jan 25, 2011, AI generated: No; Free Music Archive plays 1.4K, downloads 1.7K
- Who plays: a band from Fayetteville; line-up not stated (Bandcamp)
- Voice: the word screen found no words
- Measured: 4:28, tempo estimate 81 BPM, -14.0 LUFS integrated, loudness range 3.5 LU, peak to loudness 13.9 dB, true peak -0.1 dBTP, clipped samples 0 per million, 99.95% of the energy below 10.5 kHz, left and right correlate 1.000 (1.000 is mono)
- Edit notes: starts at once; denser stretches at about 1:11 to 1:34 and 2:46 to 3:40
- Credit line: "WILD SISTERS" by voyageurs, from TRIGRAMS (2010), CC BY 3.0, https://freemusicarchive.org/music/voyageurs/TRIGRAMS/VOYAGEURS_-_TRIGRAMS_-_04_WILD_SISTERS
- Caution: Licence rests on the Free Music Archive page and its archive.org mirror, both CC BY 3.0; the same album on the band's Bandcamp page carries that site's default, all rights reserved. Write to the band before shipping. The recording is mono.

### 4. Fotos del Otoño, "Carreteras" (psych-indie, sung in Spanish)

The band is called Photographs of Autumn and the song is about roads and pavement. Source tags: psych-rock, indie-rock, experimental pop. Guitars, live kit, a human beat that drifts a little.

- File: `assets_src/music/fotos-del-otono-carreteras/fotos-del-otono-carreteras.mp3` (MP3 320 kbit/s, 8.5 MB), from https://archive.org/download/Viaje_a_Andromeda-20875/Fotos_del_Otoo_-_07_-_Carreteras.mp3 (archive.org mirror of the Free Music Archive, track 138954)
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade B
- Pages read: https://freemusicarchive.org/music/Fotos_del_Otono/Viaje_a_Andromeda/Fotos_del_Otoo_-_Viaje_a_Andrmeda_-_07_Carreteras carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:31)
- Source says: genres Psych-Rock Indie-Rock Experimental Pop, released Jun 13, 2016, AI generated: No; Free Music Archive plays 3.1K, downloads 913
- Who plays: a band by its own account; line-up not stated (Free Music Archive biography)
- Voice: sung in Spanish about walking roads out of a city; the word screen flagged nothing explicit
- Measured: 3:28, tempo estimate 123 BPM, -11.5 LUFS integrated, loudness range 4.7 LU, peak to loudness 11.7 dB, true peak 0.2 dBTP, clipped samples 1 per million, 99.95% of the energy below 13.8 kHz, left and right correlate 0.916 (1.000 is mono)
- Edit notes: count-in, full band from 0:10, ends at 3:20
- Credit line: "Carreteras" by Fotos del Otoño, from Viaje a Andrómeda (2016), CC BY-SA 4.0, https://freemusicarchive.org/music/Fotos_del_Otono/Viaje_a_Andromeda/Fotos_del_Otoo_-_Viaje_a_Andrmeda_-_07_Carreteras
- Caution: Licence rests on the Free Music Archive page alone: the band's own site no longer answers.

### 5. Luno, "Here He Comes" (indie rock with live drums)

Indie-rock and shoegaze by a Chicago singer-songwriter whose biography names Elliott Smith, Sparklehorse and the Zombies; drums and an upright-sounding bass lead the tagger. Softer than the garage tracks, for the plaza at walking pace.

- File: `assets_src/music/luno-here-he-comes/luno-here-he-comes.mp3` (MP3 320 kbit/s, 9.1 MB), from https://archive.org/download/Null_Life-19746/Luno_-_01_-_Here_He_Comes.mp3 (archive.org mirror of the Free Music Archive, track 131095)
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade B
- Pages read: https://freemusicarchive.org/music/Luno/Null_Life/Luno_-_Null_Life_-_01_Here_He_Comes carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:31)
- Source says: genres Indie-Rock Singer-Songwriter Shoegaze, released Jan 21, 2016, AI generated: No; Free Music Archive plays 2.6K, downloads 1.2K
- Who plays: one singer-songwriter (Free Music Archive biography)
- Voice: sung in English; the lyric is printed on the artist's page and is clean
- Measured: 3:44, tempo estimate 118 BPM, -11.6 LUFS integrated, loudness range 6.1 LU, peak to loudness 12.2 dB, true peak 0.6 dBTP, clipped samples 0 per million, 99.95% of the energy below 12.0 kHz, left and right correlate 0.949 (1.000 is mono)
- Edit notes: drums alone to 0:09; breaks at 2:23 and 2:50; fades from 3:20
- Credit line: "Here He Comes" by Luno, from Null Life (2016), CC BY-SA 4.0, https://freemusicarchive.org/music/Luno/Null_Life/Luno_-_Null_Life_-_01_Here_He_Comes
- Caution: Licence rests on the Free Music Archive page; the same album on the artist's Bandcamp page carries that site's default, all rights reserved. Write to him before shipping.

### 6. Yellow Cop, "Run Run" (post-punk revival, garage)

A Mexican band; its own tags are post-punk revival, alternative rock and garage rock. Guitars over a driving beat at about 144 a minute, the fastest of the indie set.

- File: `assets_src/music/yellow-cop-run-run/yellow-cop-run-run.flac` (FLAC 44.1 kHz, 44.7 MB), from lossless free download from https://yellowcopmx.bandcamp.com/album/cyan-memories (bandcamp_free.py)
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://yellowcopmx.bandcamp.com/album/cyan-memories carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 06:55)
- Source says: genres not listed, released 2016, AI generated: not stated; Free Music Archive plays not listed, downloads not listed
- Who plays: a four-piece from Monterrey, Mexico: JJ voice and rhythm guitar, Luis Segura lead guitar, Argenis Saucedo bass, Pablo Barrera drums; written by JJ Smartz (Bandcamp)
- Voice: sung in English, a song of regret addressed to a girl, set among city lights; the lyric is printed on the band's page and is clean. Another song on the record (Antihero) is about a gunman: do not add the rest of it unread
- Measured: 3:53, tempo estimate 144 BPM, -11.6 LUFS integrated, loudness range 5.0 LU, peak to loudness 11.7 dB, true peak 0.1 dBTP, clipped samples 3 per million, 99.95% of the energy below 11.1 kHz, left and right correlate 0.818 (1.000 is mono)
- Edit notes: intro to 0:14, full band, drop from 2:32 to 2:46, coda from 3:27
- Credit line: "Run Run" by Yellow Cop, from Cyan Memories (2016), CC BY-SA 4.0, https://yellowcopmx.bandcamp.com/album/cyan-memories

### 7. Salmo, "Kaos o MoMa" (post-punk, bass-led)

A trio from near Lyon, two of them from punk and rock and the bassist from jazz, who describe themselves as a post-punk group about trout. Source tags: rock, post-rock, post-punk. The tagger puts bass guitar first and guitar second: the driving-bass track of the set. Never clips (peaks 4 dB below full scale).

- File: `assets_src/music/salmo-kaos-o-moma/salmo-kaos-o-moma.mp3` (MP3 320 kbit/s, 11.2 MB), from https://archive.org/download/Kaos_O_Labo_Piece_of_Wood-18570/Salmo_-_07_-_Kaos_o_MoMa.mp3 (archive.org mirror of the Free Music Archive, track 122685)
- Licence: CC BY 4.0 (BY-SA 4.0 on Bandcamp) (https://creativecommons.org/licenses/by/4.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Salmo/Kaos_O_Labo_Piece_of_Wood/07_Kaos_o_MoMa carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:31); https://salmo.bandcamp.com/album/kaos-o-labo-piece-of-wood carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:16)
- Source says: genres Rock Post-Rock Post-Punk, released Jul 17, 2015, AI generated: No; Free Music Archive plays 5.2K, downloads 2.4K
- Who plays: a trio from near Lyon with guests: Gregory Compagnon guitar, bass and voice, Kevin Gouthard drums, Olivier Guyomar guitars and voice (Bandcamp)
- Voice: spoken French in places; nothing explicit flagged
- Measured: 4:41, tempo estimate 136 BPM, -14.6 LUFS integrated, loudness range 6.0 LU, peak to loudness 10.5 dB, true peak -4.1 dBTP, clipped samples 0 per million, 99.95% of the energy below 9.1 kHz, left and right correlate 0.976 (1.000 is mono)
- Edit notes: drums in at 0:07; the spoken part is about 0:13 to 0:43; the main part ends at 3:33 and a second part runs to 4:30
- Credit line: "Kaos o MoMa" by Salmo, from Kaos O Labo (Piece of Wood) (2015), CC BY 4.0, https://freemusicarchive.org/music/Salmo/Kaos_O_Labo_Piece_of_Wood/07_Kaos_o_MoMa
- Caution: French spoken word may distract an English-speaking player; cut around it.

### 8. Salmo, "Rumeur sous la cascade ... nuée de gammares" (jazz-rock, live drums)

Same trio, two years earlier: source tags jazz and rock, guitar, bass and a live kit, full top end. The album is a set of pieces about the life of a trout and this one is the rumour under the waterfall: made for a fish ladder.

- File: `assets_src/music/salmo-rumeur-sous-la-cascade/salmo-rumeur-sous-la-cascade.mp3` (MP3 320 kbit/s, 9.3 MB), from https://archive.org/download/Salmo-15987/Salmo_-_03_-_Rumeur_sous_la_cascade__nue_de_gammares.mp3 (archive.org mirror of the Free Music Archive, track 98791)
- Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), check grade B
- Pages read: https://freemusicarchive.org/music/Salmo/Salmo/SALMO_-_Salmo_-_03_Rumeur_sous_la_cascade__nuee_de_gammares carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:31); https://archive.org/details/Salmo-15987 carries http://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:17)
- Source says: genres Jazz Rock, released Feb 10, 2014, AI generated: No; Free Music Archive plays 18.6K, downloads 3.8K
- Who plays: the same group, a set they play live in half an hour, recorded in a bookshop in Grandris in 2013 (Bandcamp, archive.org)
- Voice: the word screen found nothing it could trust as words
- Measured: 3:49, tempo estimate 123 BPM, -14.0 LUFS integrated, loudness range 5.9 LU, peak to loudness 13.7 dB, true peak -0.3 dBTP, clipped samples 0 per million, 99.95% of the energy below 16.3 kHz, left and right correlate 0.861 (1.000 is mono)
- Edit notes: breaks at 1:17 and 2:16; the loudest part is 2:29 to 3:36
- Credit line: "Rumeur sous la cascade ... nuée de gammares" by Salmo, from Salmo (2013), CC BY 4.0, https://freemusicarchive.org/music/Salmo/Salmo/SALMO_-_Salmo_-_03_Rumeur_sous_la_cascade__nuee_de_gammares
- Caution: Licence rests on the Free Music Archive page and its archive.org mirror, both CC BY 4.0, on an artist page the band still keeps up (it lists their 2026 record); the Bandcamp page of this album says all rights reserved. Write to them before shipping.

### 9. Tyranny is Tyranny, "Kabuki Snuff Theater" (noise rock, hardcore-adjacent)

Noise rock and metal by the source; the tagger says punk and rock with real drums. Slower and heavier than the punk track, long dynamic swells. A last part, not an opener.

- File: `assets_src/music/tyranny-is-tyranny-kabuki-snuff-theater/tyranny-is-tyranny-kabuki-snuff-theater.mp3` (MP3 320 kbit/s, 10.0 MB), from https://archive.org/download/The_Rise_of_Disaster_Capitalism-18136/Tyranny_is_Tyranny_-_04_-_Kabuki_Snuff_Theater.mp3 (archive.org mirror of the Free Music Archive, track 118330)
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Tyranny_is_Tyranny/The_Rise_of_Disaster_Capitalism/Tyranny_Is_Tyranny_-_The_Rise_Of_Disaster_Capitalism_-_04_Kabuki_Snuff_Theater carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:31); https://tyrannyistyranny.bandcamp.com/album/the-rise-of-disaster-capitalism carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:14)
- Source says: genres Metal Noise-Rock, released Apr 23, 2015, AI generated: No; Free Music Archive plays 2.8K, downloads 695
- Who plays: a band from Madison, Wisconsin; line-up not stated (Free Music Archive biography)
- Voice: shouted and half-sung English; the lyric is printed on the band's page: no swearing or slurs, but the subject is state violence (reticles, judgement, horror witnessed)
- Measured: 4:03, tempo estimate 144 BPM, -11.5 LUFS integrated, loudness range 5.3 LU, peak to loudness 13.4 dB, true peak 1.9 dBTP, clipped samples 0 per million, 99.95% of the energy below 14.8 kHz, left and right correlate 0.739 (1.000 is mono)
- Edit notes: band in at 0:07; full stop at 3:10 to 3:18; ends at 3:53
- Credit line: "Kabuki Snuff Theater" by Tyranny is Tyranny, from The Rise of Disaster Capitalism (2015), CC BY-SA 4.0, https://freemusicarchive.org/music/Tyranny_is_Tyranny/The_Rise_of_Disaster_Capitalism/Tyranny_Is_Tyranny_-_The_Rise_Of_Disaster_Capitalism_-_04_Kabuki_Snuff_Theater
- Caution: True peak above full scale (about +2 dB): turn it down before encoding. The song title is grim: show only the artist in any on-screen pop-up and keep the full line in the credits.

### 10. Angstbreaker, "2/3 Straight Edge" (hardcore punk)

Punk and hardcore by the source, three minutes, distorted guitars over a real kit. The bail reel, or the fast line off the spillway. A Leipzig hardcore band; their own site says this EP was released under CC BY-SA.

- File: `assets_src/music/angstbreaker-two-thirds-straight-edge/angstbreaker-two-thirds-straight-edge.mp3` (MP3 320 kbit/s, 7.3 MB), from https://archive.org/download/MMXVI_1810-20791/Angstbreaker_-_04_-_23_Straight_Edge.mp3 (archive.org mirror of the Free Music Archive, track 138351)
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Angstbreaker/MMXVI_1810/Angstbreaker-MMXVI-04-Two-Thirds-Straight-Edge carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:31); http://angstbreaker.org/ carries https://creativecommons.org/licenses/by-nc-sa/3.0/, https://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:15)
- Source says: genres Punk Hardcore, released Jun 03, 2016, AI generated: No; Free Music Archive plays 3.1K, downloads 664
- Who plays: a four-piece hardcore band, recorded in one day, 10 April 2016, at Heartware Studios in Leipzig (band's own site, which links to the Free Music Archive page used here)
- Voice: shouted English; nothing explicit flagged
- Measured: 3:02, tempo estimate 108 BPM, -9.2 LUFS integrated, loudness range 5.5 LU, peak to loudness 9.2 dB, true peak -0.0 dBTP, clipped samples 0 per million, 99.95% of the energy below 13.5 kHz, left and right correlate 0.763 (1.000 is mono)
- Edit notes: in at 0:03; quieter middle 1:13 to 1:30; stop at 2:03; ends at 2:42
- Credit line: "2/3 Straight Edge" by Angstbreaker, from MMXVI (2016), CC BY-SA 4.0, https://freemusicarchive.org/music/Angstbreaker/MMXVI_1810/Angstbreaker-MMXVI-04-Two-Thirds-Straight-Edge
- Caution: The BY-NC-SA link on the band's site belongs to its do-it-yourself merchandise artwork, not to the music (the page says the EP was released under CC BY-SA). Use none of the artwork.

### 11. The Crypts!, "Marie Curie" (garage punk)

Garage and new wave by the source, short, loud and funny, with a lyric about science and isotopes that suits a power station. Fastest pulse on the list.

- File: `assets_src/music/the-crypts-marie-curie/the-crypts-marie-curie.mp3` (MP3 284 kbit/s, 5.7 MB), from https://archive.org/download/Discover_Science-19412/The_Crypts_-_02_-_Marie_Curie.mp3 (archive.org mirror of the Free Music Archive, track 128703)
- Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), check grade B
- Pages read: https://freemusicarchive.org/music/The_Crypts_1935/Discover_Science/The_Crypts_-_02_-_Marie_Curie carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:31); https://archive.org/details/DiscoverScience carries http://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:05)
- Source says: genres Garage New Wave, released Dec 03, 2015, AI generated: No; Free Music Archive plays 2.7K, downloads 688
- Who plays: a five-piece from Fredericksburg, Virginia: Mike Tschirn drums, Monster Tschirn guitar, Nathaniel Miller harmonica, Craig Graziano voice, Larry Gilliam keys (archive.org item)
- Voice: sung in English about a scientist; nothing explicit flagged
- Measured: 2:39, tempo estimate 172 BPM, -11.5 LUFS integrated, loudness range 4.2 LU, peak to loudness 11.3 dB, true peak -0.2 dBTP, clipped samples 0 per million, 99.95% of the energy below 9.9 kHz, left and right correlate 0.872 (1.000 is mono)
- Edit notes: intro to 0:09, ends at 2:32 with a short tag at 2:35
- Credit line: "Marie Curie" by The Crypts!, from Discover Science (2012), CC BY 4.0, https://freemusicarchive.org/music/The_Crypts_1935/Discover_Science/The_Crypts_-_02_-_Marie_Curie
- Caution: The band's Bandcamp text says the album is CC BY 4.0, and so does the archive.org item, uploaded from an account in the singer's name; only the licence field on the Bandcamp page says BY-NC-SA. The file here is the one published under CC BY 4.0. Keep a copy of the text, and write to the band before shipping.

### 12. Square People, "Write it Down" (jazz-funk, live drums)

The strongest live kit in the set (drum kit at 0.48 in the tagger, snare, hi-hat and cymbal all present) with saxophone and brass. A Nashville group's film soundtrack, tagged pop, jazz and psychedelic. The pick for a technical ledge session.

- File: `assets_src/music/square-people-write-it-down/square-people-write-it-down.flac` (FLAC 44.1 kHz, 18.0 MB), from lossless free download from https://squarepeople.bandcamp.com/track/write-it-down (bandcamp_free.py)
- Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), check grade A
- Pages read: https://squarepeople.bandcamp.com/track/write-it-down carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 06:57); https://freemusicarchive.org/music/Square_People/Mysteries_and_Secrets_Unzipped_Soundtrack/Square_People_-_Mysteries_and_Secrets_Unzipped-_Soundtrack_-_05_Write_it_Down1 carries https://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:31)
- Source says: genres Rock, released Jan 10, 2013, AI generated: No; Free Music Archive plays 5.7K, downloads 33.4K
- Who plays: a Nashville combo; masters credited to Chris Murray, Craig Schenker and Tommy Stangroom (Bandcamp)
- Voice: the word screen found no words
- Measured: 3:10, tempo estimate 144 BPM, -11.4 LUFS integrated, loudness range 5.0 LU, peak to loudness 11.4 dB, true peak 0.0 dBTP, clipped samples 0 per million, 99.95% of the energy below 9.3 kHz, left and right correlate 0.955 (1.000 is mono)
- Edit notes: starts at once; stops at 1:12 and 1:20 (good trick beats); ends at 3:06
- Credit line: "Write it Down" by Square People, from Mysteries and Secrets Unzipped: Soundtrack (2012), CC BY 4.0, https://squarepeople.bandcamp.com/track/write-it-down
- Caution: On FMA the same track is CC BY 3.0; on the artists' Bandcamp page it is CC BY 4.0. Credit them either way.

### 13. Quantum Jazz, "Orbiting A Distant Planet" (jazz-funk, live drums)

Recorded over one weekend session: drums, double bass, guitar and piano with room to breathe (the widest dynamic range of the set). Put it under long carving runs.

- File: `assets_src/music/quantum-jazz-orbiting-a-distant-planet/quantum-jazz-orbiting-a-distant-planet.flac` (FLAC 44.1 kHz, 31.0 MB), from https://archive.org/download/01-intro_202201/07%20-%20Orbiting%20A%20Distant%20Planet.flac
- Licence: CC BY-SA 4.0 (3.0 on FMA) (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Quantum_Jazz/End_of_Line/07_-_Quantum_Jazz_-_Orbiting_A_Distant_Planet carries https://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:31); https://archive.org/details/jamendo-104389 carries http://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:16); https://archive.org/details/01-intro_202201 carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:05)
- Source says: genres Jazz, released May 09, 2012, AI generated: No; Free Music Archive plays 37.2K, downloads 13.6K
- Who plays: a Danish jazz group, recorded over a weekend session in May 2011; line-up not stated (Free Music Archive, archive.org)
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 4:29, tempo estimate 108 BPM, -16.5 LUFS integrated, loudness range 3.6 LU, peak to loudness 20.2 dB, true peak 3.7 dBTP, clipped samples 4 per million, 99.95% of the energy below 18.4 kHz, left and right correlate 0.911 (1.000 is mono)
- Edit notes: steady; break at 3:47 to 3:54; fades from 4:17
- Credit line: "Orbiting A Distant Planet" by Quantum Jazz, from End of Line (2011), CC BY-SA 4.0, https://freemusicarchive.org/music/Quantum_Jazz/End_of_Line/07_-_Quantum_Jazz_-_Orbiting_A_Distant_Planet
- Caution: Very dynamic and quiet on average, so it disappears under wheel noise unless it is brought up and compressed.

### 14. Milton Arias Trio, "10 Cuadras" (jazz-funk, live drums)

An Argentine trio playing live in a studio, bass, piano and drums, a tune by the leader, and the loosest clock of the set, which is the point. The long, patient track.

- File: `assets_src/music/milton-arias-trio-10-cuadras/milton-arias-trio-10-cuadras.flac` (FLAC 44.1 kHz, 30.7 MB), from https://archive.org/download/envivoen1961audioestudio/Milton%20Arias%20Trio%20-%20En%20Vivo%20en%201961%20AudioEstudio%20-%2002%2010%20Cuadras.flac
- Licence: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://miltonarias.bandcamp.com/album/en-vivo-en-1961-audioestudio carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 07:17); https://archive.org/details/envivoen1961audioestudio carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 06:55)
- Source says: genres not listed, released February 1, 2012, AI generated: not stated; Free Music Archive plays not listed, downloads not listed
- Who plays: Milton Arias bass, Martin Barroso piano, Exequiel Garcia drums; written by Arias; recorded live on 6 and 7 November 2011 in Cordoba, Argentina (Bandcamp)
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 4:44, tempo estimate 96 BPM, -12.4 LUFS integrated, loudness range 6.5 LU, peak to loudness 12.8 dB, true peak 0.4 dBTP, clipped samples 0 per million, 99.95% of the energy below 10.1 kHz, left and right correlate 0.671 (1.000 is mono)
- Edit notes: builds slowly; break at 3:38 to 3:50
- Credit line: "10 Cuadras" by Milton Arias Trio, from En Vivo En 1961 Audio Estudio (2012), CC BY-SA 4.0, https://miltonarias.bandcamp.com/album/en-vivo-en-1961-audioestudio
- Caution: Nearly five minutes; plan an edit.

### 15. The Good Lawdz, "One For Brownie" (soul-jazz, organ)

The nearest thing to soul that the licence search turned up: guitar, organ and drums from France, recorded in one afternoon straight to tape and mixed in mono, tagged jazz, blues, funk, gospel and soul. Warm, slow swing, loud dips and swells.

- File: `assets_src/music/the-good-lawdz-one-for-brownie/the-good-lawdz-one-for-brownie.flac` (FLAC 44.1 kHz, 23.8 MB), from https://archive.org/download/ALilSumthinSumthin-TheGoodLawdz/The%20Good%20Lawdz%20-%20A%20Lil%20Sumthin%27%20Sumthin%27%20-%2002%20One%20For%20Brownie.flac
- Licence: CC BY-SA 4.0 (3.0 on FMA and archive.org) (https://creativecommons.org/licenses/by-sa/4.0/), check grade A
- Pages read: https://thegoodlawdz.bandcamp.com/track/one-for-brownie carries https://creativecommons.org/licenses/by-sa/4.0/ (2026-11-25 06:57); https://archive.org/details/ALilSumthinSumthin-TheGoodLawdz carries http://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 06:55); https://freemusicarchive.org/music/The_Good_Lawdz/A_Lil_Sumthin_Sumthin/The_Good_Lawdz_-_A_Lil_Sumthin_Sumthin_-_02_One_For_Brownie carries https://creativecommons.org/licenses/by-sa/3.0/ (2026-11-25 07:31)
- Source says: genres Jazz Funk Hip-Hop, released Sep 12, 2013, AI generated: No; Free Music Archive plays 10.9K, downloads 6.2K
- Who plays: Slikk Tim guitar, Yoann Turpin organ, Yvan Keller drums; all compositions by Slikk Tim and Yoann Turpin (Bandcamp)
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 4:36, tempo estimate 108 BPM, -16.8 LUFS integrated, loudness range 11.7 LU, peak to loudness 15.2 dB, true peak -1.6 dBTP, clipped samples 0 per million, 99.95% of the energy below 10.1 kHz, left and right correlate 0.977 (1.000 is mono)
- Edit notes: guitar alone and quiet to about 2:03, organ from 2:19, loudest 3:29 to 4:13: start late
- Credit line: "One For Brownie" by The Good Lawdz, from A Lil Sumthin' Sumthin' (2012), CC BY-SA 4.0, https://thegoodlawdz.bandcamp.com/track/one-for-brownie
- Caution: No singing. No soul vocal with a usable licence was found.

### 16. Broke For Free, "My Always Mood" (dusty instrumental hip-hop)

Instrumental hip-hop with a kit and guitar in the tagger rather than a drum machine; tagged chill, electronic, instrumental hip-hop beats. The practice-mode track.

- File: `assets_src/music/broke-for-free-my-always-mood/broke-for-free-my-always-mood.flac` (FLAC 44.1 kHz, 37.5 MB), from https://archive.org/download/DirectionlessEP/Broke%20For%20Free%20-%20Directionless%20EP%20-%2002%20My%20Always%20Mood.flac
- Licence: CC BY 3.0 (4.0 on Bandcamp) (https://creativecommons.org/licenses/by/3.0/), check grade A
- Pages read: https://archive.org/details/DirectionlessEP carries http://creativecommons.org/licenses/by/3.0/ (2026-11-25 06:55); https://brokeforfree.bandcamp.com/album/directionless-ep carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 06:57); https://freemusicarchive.org/music/Broke_For_Free/Directionless_EP/Broke_For_Free_-_Directionless_EP_-_02_My_Always_Mood/ carries https://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:31)
- Source says: genres Electronic Minimal Electronic, released Jan 18, 2011, AI generated: No; Free Music Archive plays 55.4K, downloads 19.6K
- Who plays: one producer, Tom Cascino (archive.org item)
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 3:09, tempo estimate 144 BPM, -11.4 LUFS integrated, loudness range 4.2 LU, peak to loudness 13.2 dB, true peak 1.8 dBTP, clipped samples 110 per million, 99.95% of the energy below 20.5 kHz, left and right correlate 0.830 (1.000 is mono)
- Edit notes: sparse hits to 0:23, then the beat; breaks at 0:55 and 1:53; ends at 3:05
- Credit line: "My Always Mood" by Broke For Free, from Directionless EP (2011), CC BY 3.0, https://archive.org/details/DirectionlessEP
- Caution: Whether every sound was played or some were sampled is not stated. Another track on the same EP (Night Owl) has 3.7 million downloads on the Free Music Archive and is heard all over online video; this one has 19,600.

### 17. C. Scott, "Enjoyable to Know" (dusty instrumental hip-hop)

Piano and kit, a muffled top end (almost nothing above 4.5 kHz), straight half-time pulse. The dustiest of the two beats.

- File: `assets_src/music/c-scott-enjoyable-to-know/c-scott-enjoyable-to-know.mp3` (MP3 320 kbit/s, 8.5 MB), from https://archive.org/download/Stage_Theory_Beats_vol_3-13218/C_Scott_-_15_-_Enjoyable_to_Know.mp3 (archive.org mirror of the Free Music Archive, track 75026)
- Licence: CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/), check grade B
- Pages read: https://freemusicarchive.org/music/C_Scott/Stage_Theory_Beats_vol_3/CScott_-_Stage_Theory_Beats_vol_3_-_15_Enjoyable_to_Know1 carries https://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:31); https://archive.org/details/Stage_Theory_Beats_vol_3-13218 carries http://creativecommons.org/licenses/by/3.0/ (2026-11-25 07:17)
- Source says: genres Hip-Hop Trip-Hop, released Jan 03, 2013, AI generated: No; Free Music Archive plays 5.2K, downloads 3.5K
- Who plays: not stated; the Free Music Archive biography only says: beats with the thickness
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 3:27, tempo estimate 86 BPM, -11.9 LUFS integrated, loudness range 9.0 LU, peak to loudness 11.6 dB, true peak -0.3 dBTP, clipped samples 0 per million, 99.95% of the energy below 4.5 kHz, left and right correlate 0.819 (1.000 is mono)
- Edit notes: held chords with no drums to 0:44: start there; break at 1:51 to 2:02; ends at 3:08
- Credit line: "Enjoyable to Know" by C. Scott, from Stage Theory (Beats vol. 3) (2012), CC BY 3.0, https://freemusicarchive.org/music/C_Scott/Stage_Theory_Beats_vol_3/CScott_-_Stage_Theory_Beats_vol_3_-_15_Enjoyable_to_Know1
- Caution: Beat tapes often sample older records, and a CC licence cannot cover somebody else's sample. Ask, or swap, before shipping. Licence rests on the Free Music Archive page and its mirror; the album is gone from his Bandcamp, where the other records are all rights reserved.

### 18. Unheard Music Concepts, "The Days Go Slow" (title, sparse piano)

Sparse piano with upright bass, improvised, quiet and unhurried; tagged modern jazz. The safer title piece if the Fog Lake voice is a problem, and good for the results screen.

- File: `assets_src/music/unheard-music-concepts-the-days-go-slow/unheard-music-concepts-the-days-go-slow.mp3` (MP3 320 kbit/s, 7.3 MB), from https://archive.org/download/Harbour-21067/Unheard_Music_Concepts_-_02_-_The_Days_Go_Slow.mp3 (archive.org mirror of the Free Music Archive, track 139989)
- Licence: CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/), check grade A
- Pages read: https://freemusicarchive.org/music/Unheard_Music_Concepts/Harbour/UnheardMusicConcepts__02_The_Days_Go_Slow carries https://creativecommons.org/licenses/by/4.0/ (2026-11-25 07:31)
- Source says: genres Modern Jazz, released Jul 13, 2016, AI generated: No; Free Music Archive plays 18.4K, downloads 2K
- Who plays: piano, sax or clarinet, and upright bass, improvised; the players say they play without agreed chords or tempo (Free Music Archive biography)
- Voice: instrumental: the tagger gives singing and speech close to zero
- Measured: 2:34, tempo estimate 89 BPM, -19.0 LUFS integrated, loudness range 6.1 LU, peak to loudness 16.4 dB, true peak -2.6 dBTP, clipped samples 0 per million, 99.95% of the energy below 5.9 kHz, left and right correlate 0.682 (1.000 is mono)
- Edit notes: quiet throughout, small gaps between phrases
- Credit line: "The Days Go Slow" by Unheard Music Concepts, from Harbour (2016), CC BY 4.0, https://freemusicarchive.org/music/Unheard_Music_Concepts/Harbour/UnheardMusicConcepts__02_The_Days_Go_Slow
- Caution: Closest to library music of the eighteen. The artists ask (beyond CC BY) that the track not be remixed into other music; plain use in a game or video is what they invite.

## How I would use them

- Title: 1, or 18 if a sparser piece is wanted (1 is a hazy wash at one level, 18 has space around it).
- First minute of a run: 2, 6 or 4. Plaza at walking pace: 5 or 15.
- Fast lines and the spillway: 11, then 10. Last part: 9.
- Ledges and manuals: 12 or 16. Long carving runs: 13 or 14. Practice mode: 16 or 17.
- By the fish ladder: 8, from an album of pieces about the life of a trout; 7 is the same trio.
- If only a few can be cleared and listened to first: 2, 6, 12, 14, 9, 7, 15, 13 (grade A, groups of players by their own pages), then 10, 16, 1, 18, then the B ones 11, 8, 3, 4, 5, 17.
- Level matching: the set runs from -8.6 LUFS (2) to -19.0 (18). Bring everything to about -16 LUFS integrated, with true peaks at -1 dBTP, before encoding: the last column of the table gives the gain each one needs. Run the numbers again after encoding.
- Little-heard music: the Free Music Archive counts 0.7 to 33 thousand downloads for every track it lists here, so few viewers will know them from other videos. The caution is 16, whose EP also holds a track with 3.7 million downloads.

## For the film of one run (two minutes), measured on 2026-11-26

A film of one run takes one track that is not share-alike (a video cut to a BY-SA track has to be released under BY-SA, see above): "erik" (Fog Lake), "Write it Down" (Square People) or
"The Days Go Slow" (Unheard Music Concepts), all CC BY 4.0. "Kaos o MoMa" and "My Always Mood" were left out of the choice (the second because nobody says whether its drums are sampled).
The film's second is the run's second: the first event is 0.05 s after the film begins, the last trick is in hand down at about 120 s of the run, and a film ends 4 s after it.

`film_music.py look`: where a track has to begin for its last hit to fall on the end of a film of 120 s.

| track | length | beat | what it does | begins at | in the film |
|---|---|---|---|---|---|
| Write it Down | 190.2 s | 144 a minute, pulse 0.46 | even, stops at 71.5 and 79.9 to 82.3 s of the track, loudest at 132.7 to 152.9, last hit 185.17, rings on to 190 | **65.17 s** | two stops in the first quarter of a minute (6.3, 14.7 s), loudest from 67 to 88 s, last hit on 120.0, then it rings out over the result |
| erik | 169.7 s | 77 a minute, pulse 0.40, no drum kit | one level, thins out from 157 s, no clean end (its last hit at 168.2 is a click) | 48.22 s | even all through, thinner from 109 s, it is over at 121.5 |
| The Days Go Slow | 154.4 s | no beat that holds (pulse 0.18) | last third 3 to 4 dB louder, last chord at 149.67 | 29.67 s | the louder third from about 80 s, last chord on 120.0 |

The listening model: ten seconds of skating (six windows of runs with the final sound, rendered live: `LIVE=1 tools/audio/render_set.sh GAME OUT TAPES`) with each track at three places of the film (at 10, 60 and 95 s; a setting of the music 7 of 10 is the game's own level, about 9 dB under the skating). 18 clips each, p of "a recording of real skateboarding":

| track | setting of the music | dB under the skating and the place | p, middle | p, lowest | under 0.5 |
|---|---|---|---|---|---|
| no music | - | - | 0.93 | 0.89 | 0 |
| erik | 6 | 11.5 | 0.96 | 0.78 | 0 |
| erik | **7** | 8.8 | 0.96 | 0.79 | 0 |
| erik | 8 | 6.5 | 0.97 | 0.78 | 0 |
| The Days Go Slow | 6 | 13.4 | 0.91 | 0.71 | 0 |
| The Days Go Slow | 7 | 10.7 | 0.91 | 0.59 | 0 |
| The Days Go Slow | 8 | 8.4 | 0.89 | 0.62 | 0 |
| Write it Down | 4 | 19.2 | 0.90 | 0.66 | 0 |
| Write it Down | 5 | 15.3 | 0.90 | 0.51 | 0 |
| Write it Down | 6 | 12.2 | 0.88 | 0.48 | 1 |
| Write it Down | 7 | 9.5 | 0.85 | 0.32 | 2 |
| Write it Down | 8 | 7.2 | 0.78 | 0.33 | 2 |

Its drums are what costs (1.5 to 10 kHz is where wheels and tricks live): in an earlier test of four windows a low-pass at 1.5 kHz gave 0.91 where the plain track had 0.57, but it changes the music, so it is not done. In the three weakest windows of the critic's runs (exact films, setting 7)
the ten tracks of the game's radio give: no music 0.94 (lowest 0.80), erik 0.95 (0.88), Orbiting A Distant Planet 0.94 (0.82), One For Brownie 0.91 (0.77), Kaos o MoMa 0.90 (0.85), 2/3 Straight Edge 0.89 (0.61), We All Fall Down 0.86 (0.71), The Days Go Slow 0.86 (0.70), My Always Mood 0.76 (0.41), Write it Down 0.75 (0.33), Run Run 0.68 (0.36).

**So:** the film that a blind judge is going to hear: `--track=fog-lake-erik@48.2` (no drums to be taken for wheels, the game's own level, ends by itself 1.5 s after the last trick). The film for people, with a beat and an end: `--track=square-people-write-it-down@65.17@-6` (six dB less than the game has it: 15 dB under the skating; starts at 65.17 s, so its last hit is on the last trick: the number after @ is 185.17 minus the second the last trick lands).
`@` after the name: the second to begin at, and then how many dB more or less than the game has it. Such a film has the music under the skating from its first picture, once, to its own end, and nothing after it.

How loud the film may be (`film_music.py loud`, the five critic runs with the final sound; the game's peaks sit at -1.2 dBFS, its loudness is -26.1 LUFS): the hits keep their height as long as they are not pushed into the limiter. ffmpeg `-af "volume=3dB,alimiter=limit=0.87:attack=2:release=60:level=false:latency=true"`:

| gain | LUFS | hits lowered, middle | nine in ten by less than | by more than 3 dB | p of the model, middle / lowest (6 clips) |
|---|---|---|---|---|---|
| 0 | -26.1 | 0.0 dB | 0.0 dB | 0% | 0.94 / 0.43 |
| +1 dB | -25.2 | 0.0 | 0.5 | 0% | 0.94 / 0.39 |
| **+3 dB** | **-23.4** | 0.6 | 2.5 | 4% | 0.94 / 0.47 |
| +5 dB | -21.8 | 2.6 | 4.5 | 43% | 0.95 / 0.54 |

+3 dB is as loud as a film can be made before the limiter takes the hits down for most of them (pairs.py levels both sides to -23 LUFS); for -14 LUFS, what video sites play at, it would have to hold them down far more than the +5 dB row does.

Commands: `.venv/bin/python -I tools/audio/film_music.py look` | `ask DIR NAME@S … --levels 4 5 6 7 8` (`--without` leaves tracks out) | `loud DIR NAME … --gain 0 1 3 5 --ask NAME@S …`; `.venv/bin/python -I tools/audio/ask_tracks.py DIR NAME@S …` (DIR: folder of renders by `tools/audio/render_set.sh`).

## What is missing

- No soul singer with a usable licence turned up. The archive.org items labelled soul and CC0 are commercial records re-uploaded under a false tag, so none were taken. The nearest is the organ trio (15).
- No hardcore track that is both short and clean of heavy limiting (10 is mastered at -9.2 LUFS).
- Two beats (16, 17) are as close to dusty sampled hip-hop as the licences allow. I found no statement from either artist on whether the sounds were played or sampled.
- 3 is a mono recording, and 15 was mixed in mono (its channels correlate 0.98): widen neither, they sit in the middle of the mix.
- 11 of the 18 are MP3 here (284 to 320 kbit/s): numbers 2, 3, 4, 5, 7, 8, 9, 10, 11, 17, 18. The rest are lossless: 1, 6, 12, 13, 14, 15, 16. Lossless copies of 2 and 9 sit behind an email form on Bandcamp, 7 is paid there, and 3 and 11 are offered there under a licence field that does not match, so none of those was taken.


## Looked at and not used

| Track | Why |
|---|---|
| BOPD - aint no thing (CC BY 3.0) | drum machine and sampler lead the tagger, so probably sampled |
| Brad Sucks - Bad Sign, Certain Death (CC BY-SA 3.0 on FMA) | his Bandcamp says all rights reserved, and the compilation item on archive.org says BY-NC-ND |
| Broke For Free - As Colourful As Ever (CC BY on Bandcamp) | the Free Music Archive lists the same album, Layers, as CC BY-NC |
| Bruce H McCosar, Pharmacopia, Earth and Moon, William Ross Chernoff | jazz and home studio pieces with a usable licence but little energy or no drums in the tagger |
| Chris Zabriskie, Unheard Music Concepts (others) | ambient library music, not skate-video music |
| Conway Hambone - Live at The Social (CC BY-SA 3.0 on archive.org) | their Bandcamp is BY-NC-ND |
| Fog Lake - lost love letters (CC BY 4.0) | mild swear word in the screen; erik chosen instead |
| Incompetech | ruled out by the brief |
| Jahzzar - March Madness (CC BY-SA 4.0) | instrumental rock with a clean licence and a lossless file, but the artist offers his catalogue for adverts; first reserve for 3: https://jahzzar.bandcamp.com/album/message |
| MELA - Mitch's brew (CC BY-SA 4.0 on archive.org) | the item was uploaded by somebody else, and the group's own Bandcamp pages say all rights reserved |
| Man Bites Dog - College Rock (CC BY-SA 3.0 on FMA) | the band's Bandcamp page for the same EP says all rights reserved; loud and clipped (182 samples per million at full scale) |
| Monplaisir - Harsh and Soft (CC0) | tagger hears noise, ambient and electronics, no drum kit |
| Musopen | the site refused automated reading (HTTP 403), so it was not searched |
| Revolution Void - Scattered Knowledge (CC BY 3.0) | nu-jazz drums with electronics; reserve if the beats are dropped: https://freemusicarchive.org/music/Revolution_Void/The_Politics_of_Desire/revolution_void_-_10_-_scattered_knowledge |
| Square People - I'm Not Nervous (CC BY 4.0) | good live drums and sax, second track by the same group; reserve: https://squarepeople.bandcamp.com/track/im-not-nervous |
| Sunspot, Portrayal, Cullah | their Bandcamp pages say all rights reserved |
| The Crypts! - Junky Magician (CC BY 4.0) | drug lyric |
| U.S. Army Blues - Walk That Dog | Public Domain Mark is on the recording; nobody on the page says who wrote the tune, so the composition is unchecked |
| UNKNW, Black Math, Juanitos, lo-fi is sci-fi | squashed and clipped (-4 to -8 LUFS, up to 10,000 clipped samples per million) |
| Vienna Ditto - Ugly (CC BY 4.0 on FMA) | electronic leaning; their later Bandcamp releases are BY-NC |
| Voodoo Puppets - Sweet Hell (CC BY 3.0) | very loud, 407 clipped samples per million, mild swearing in the word screen |
| Wikimedia Commons | six searches of its audio on 2026-11-25 turned up AI-made songs, remix stems, sound effects and short low-bitrate clips |
| archive.org items tagged soul and CC0 | commercial recordings re-uploaded under a false licence tag |
| ccMixter | nothing with a real band in the wanted feels |
