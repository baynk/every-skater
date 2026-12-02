# Openly licensed footage: pages, authors, licences

Written by `tools/track/open_sources.py` from each download's `source.json` (what its page said on 2026-11-25; all of them together in `open_sources.json`) and the exported segments. 110 open segments from 32 films and bursts; 49 downloads, 1.8 GB, in `refs/clips/open/`.

## How the licences were checked

- Wikimedia Commons: `tools/track/fetch_open.py` asks the file page itself (licence, author, licence templates in its text) and refuses anything but CC0, public domain, CC BY or CC BY-SA, then checks the file's SHA-1. Photo bursts: every single photograph's page was asked (`fetch_bursts.py`).
- Internet Archive: the item's own record (`licenseurl`), then the file's MD5.
- The films of the first round: rows of `refs/clips/README.md`.
- No account, no YouTube, nothing with NC, ND or an unclear licence.

## Whom to credit

Every film or burst a segment was taken from, one line each. `credit` in every segment and in every cut of `moves.json` says the same. CC BY and BY-SA also ask to say what was changed: "motion tracked from the film".

- "Baker 3-Not." by Half Infamous, CC BY-SA 2.5, http://creativecommons.org/licenses/by-sa/2.5/, https://archive.org/details/HalfInfamousBaker3Not **(share-alike)**
- "BR4 PROMO" by (no creator given; see the item page), CC BY 3.0, http://creativecommons.org/licenses/by/3.0/, https://archive.org/details/theotherbrcBR4PROMO
- "BRC - Go Film Skate Day" by (no creator given; see the item page), CC BY 3.0, http://creativecommons.org/licenses/by/3.0/, https://archive.org/details/BRCGoFilmSkateDay
- "Re-Bruce" by (no creator given; see the item page), CC BY 2.5, http://creativecommons.org/licenses/by/2.5/, https://archive.org/details/ReBruce
- "da phat promo" by daphat, Public domain (CC dedication), http://creativecommons.org/licenses/publicdomain/, https://archive.org/details/daphatdaphatpromoDaPhat05mpeg
- "Day of the Town (2017-09-09) - Skateboarding - 0022.webm" by Zelio007, CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0, https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0022.webm **(share-alike)**
- "Day of the Town (2017-09-09) - Skateboarding - 0099.webm" by Zelio007, CC BY-SA 4.0, https://creativecommons.org/licenses/by-sa/4.0, https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0099.webm **(share-alike)**
- "Freeride Skateboarding & Downhill Slides.webm" by GravitySkateboards, CC BY 3.0, https://creativecommons.org/licenses/by/3.0, https://commons.wikimedia.org/wiki/File:Freeride_Skateboarding_%26_Downhill_Slides.webm
- "Frontside crook.gif" by Computer0001, CC0, http://creativecommons.org/publicdomain/zero/1.0/deed.en, https://commons.wikimedia.org/wiki/File:Frontside_crook.gif
- "A Game of SKATE" by Dan Callahan, CC BY-SA 2.5, http://creativecommons.org/licenses/by-sa/2.5/, https://archive.org/details/DanCallahanAGameofSKATE **(share-alike)**
- "My pulling off my highest ollie" by Samuel Walton, CC BY-SA 2.5, http://creativecommons.org/licenses/by-sa/2.5/, https://archive.org/details/SamuelWaltonMypullingoffmyhighestollie **(share-alike)**
- "Iso-Villunen Skatepark, Tampere, Finland.webm" by Mikael Maffei, CC BY 3.0, https://creativecommons.org/licenses/by/3.0, https://commons.wikimedia.org/wiki/File:Iso-Villunen_Skatepark,_Tampere,_Finland.webm
- "Skateboarding" by maner76, CC0, https://creativecommons.org/publicdomain/zero/1.0/, https://archive.org/details/mov-0036-1
- "Paris en skateboard électrique - Vimeo.webm" by Evolve Skateboards France, CC BY 3.0, https://creativecommons.org/licenses/by/3.0, https://commons.wikimedia.org/wiki/File:Paris_en_skateboard_%C3%A9lectrique_-_Vimeo.webm
- "Skateboard-wedstrijden-527161.ogv" by Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder), CC BY-SA 3.0 nl, https://creativecommons.org/licenses/by-sa/3.0/nl/deed.en, https://commons.wikimedia.org/wiki/File:Skateboard-wedstrijden-527161.ogv **(share-alike)**
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 03820.jpg to 03848" by RuinDig/Yuki Uchida, CC BY 4.0, https://creativecommons.org/licenses/by/4.0, https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 04475.jpg to 04507" by RuinDig/Yuki Uchida, CC BY 4.0, https://creativecommons.org/licenses/by/4.0, https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 02925.jpg to 03022" by RuinDig/Yuki Uchida, CC BY 4.0, https://creativecommons.org/licenses/by/4.0, https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 05547.jpg to 05731" by RuinDig/Yuki Uchida, CC BY 4.0, https://creativecommons.org/licenses/by/4.0, https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo
- "Vans Shop Riot 2014 - Czech Rep. & Slovakia - Teaser.webm" by Vans Europe, CC BY 3.0, https://creativecommons.org/licenses/by/3.0, https://commons.wikimedia.org/wiki/File:Vans_Shop_Riot_2014_-_Czech_Rep._%26_Slovakia_-_Teaser.webm
- "A Weekend In Oregon.webm" by Salomon Snowboards, CC BY 3.0, https://creativecommons.org/licenses/by/3.0, https://commons.wikimedia.org/wiki/File:A_Weekend_In_Oregon.webm
- "Day of the Town (2017-09-09) - Skateboarding - 0096.webm" by Zelio007, CC BY-SA 4.0, https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0096.webm **(share-alike)**
- "Ilosaarirock Skateboarding Competition- Best Trick.webm" by Antti Makkonen, CC BY 3.0, https://commons.wikimedia.org/wiki/File:Ilosaarirock_Skateboarding_Competition-_Best_Trick.webm
- "Kenyan skateboarding.webm" by Drewperez1, CC BY-SA 4.0, https://commons.wikimedia.org/wiki/File:Kenyan_skateboarding.webm **(share-alike)**
- "Skate montage from Paris - Vimeo.webm" by Dragos Hanciu, CC BY 3.0, https://commons.wikimedia.org/wiki/File:Skate_montage_from_Paris_-_Vimeo.webm
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 04183-04229 video.webm" by RuinDig/Yuki Uchida, CC BY 4.0, https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_04183-04229_video.webm
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 09322-09370 video.webm" by RuinDig/Yuki Uchida, CC BY 4.0, https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09322-09370_video.webm
- "Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17 09889-09972 video.webm" by RuinDig/Yuki Uchida, CC BY 4.0, https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09889-09972_video.webm
- "Kickflip.ogv" by Medvedev, CC BY-SA 3.0, https://commons.wikimedia.org/wiki/File:Kickflip.ogv **(share-alike)**
- "Ollie 1.ogv" by Medvedev, CC BY-SA 3.0, https://commons.wikimedia.org/wiki/File:Ollie_1.ogv **(share-alike)**
- "Ollie 2.ogv" by Medvedev, CC BY-SA 3.0, https://commons.wikimedia.org/wiki/File:Ollie_2.ogv **(share-alike)**
- "Shove it.webm" by TheContreOfficial, CC BY 3.0, https://commons.wikimedia.org/wiki/File:Shove_it.webm

## What was taken from what

| footage | page | author | licence | segments (grade) |
|---|---|---|---|---|
| `open/baker-3-not` | https://archive.org/details/HalfInfamousBaker3Not | Half Infamous | CC BY-SA 2.5 | `bak_getup` (C) |
| `open/brc-br4-promo` | https://archive.org/details/theotherbrcBR4PROMO | (no creator given; see the item page) | CC BY 3.0 | `br4_fall` (B), `br4_getup` (B), `br4_hands` (B) |
| `open/brc-go-film-skate-day` | https://archive.org/details/BRCGoFilmSkateDay | (no creator given; see the item page) | CC BY 3.0 | `brc_wallride` (C) |
| `open/brc-re-bruce` | https://archive.org/details/ReBruce | (no creator given; see the item page) | CC BY 2.5 | `brc_stair_kf` (B) |
| `open/da-phat` | https://archive.org/details/daphatdaphatpromoDaPhat05mpeg | daphat | Public domain (CC dedication) | `dp_ledge` (C), `dp_manual` (B), `dp_push` (B) |
| `open/day-of-town-0022` | https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0022.webm | Zelio007 | CC BY-SA 4.0 | `dt22_axle` (B), `dt22_melon` (B), `dt22_slash` (B) |
| `open/day-of-town-0099` | https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0099.webm | Zelio007 | CC BY-SA 4.0 | `dt99_grind` (B) |
| `open/freeride-slides` | https://commons.wikimedia.org/wiki/File:Freeride_Skateboarding_%26_Downhill_Slides.webm | GravitySkateboards | CC BY 3.0 | `fr_slide1` (B), `fr_slide2` (B), `fr_slide3` (B) |
| `open/frontside-crook-gif` | https://commons.wikimedia.org/wiki/File:Frontside_crook.gif | Computer0001 | CC0 | `fcrook` (B) |
| `open/game-of-skate` | https://archive.org/details/DanCallahanAGameofSKATE | Dan Callahan | CC BY-SA 2.5 | `gos_3shove` (B), `gos_bs180rev` (B), `gos_bsflip` (B), `gos_fall` (B), `gos_fall_body` (B), `gos_fbs180` (B), `gos_fs180` (B), `gos_fs180b` (B), `gos_fsflip` (B), `gos_heel` (B), `gos_indy` (B), `gos_rev` (B), `gos_slip` (C), `gos_stumble` (B), `gos_tre` (B) |
| `open/high-ollie` | https://archive.org/details/SamuelWaltonMypullingoffmyhighestollie | Samuel Walton | CC BY-SA 2.5 | `high_ollie` (B) |
| `open/iso-villunen` | https://commons.wikimedia.org/wiki/File:Iso-Villunen_Skatepark,_Tampere,_Finland.webm | Mikael Maffei | CC BY 3.0 | `iso_carve` (B), `iso_push` (B) |
| `open/maner76-school` | https://archive.org/details/mov-0036-1 | maner76 | CC0 | `man_easy` (B), `man_kf` (B), `man_kf_off` (B), `man_side` (B), `man_side_off` (B), `man_sketchy` (B), `man_sketchy_off` (B), `man_step` (B), `man_step_off` (B), `man_vkf` (B) |
| `open/paris-electrique` | https://commons.wikimedia.org/wiki/File:Paris_en_skateboard_%C3%A9lectrique_-_Vimeo.webm | Evolve Skateboards France | CC BY 3.0 | `pe_carve1` (B), `pe_carve2` (B) |
| `open/polygoon-1980-a` | https://commons.wikimedia.org/wiki/File:Skateboard-wedstrijden-527161.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl | `pol_fak` (B), `pol_fwd` (B), `pol_fwd2` (B) |
| `open/tokyo-burst-nishiya-3` | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo (every photograph has its own page, first [03820](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_03820.jpg), last [03848](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_03848.jpg)) | RuinDig/Yuki Uchida | CC BY 4.0 | `nis_heel` (B), `nis_sit` (B) |
| `open/tokyo-burst-nishiya-5` | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo (every photograph has its own page, first [04475](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_04475.jpg), last [04507](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_04507.jpg)) | RuinDig/Yuki Uchida | CC BY 4.0 | `nis5_fall` (B), `nis5_heel` (B) |
| `open/tokyo-burst-oda-run` | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo (every photograph has its own page, first [02925](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_02925.jpg), last [03022](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_03022.jpg)) | RuinDig/Yuki Uchida | CC BY 4.0 | `oda_5050` (B), `oda_crook` (B), `oda_flip` (B), `oda_land` (B), `oda_stair` (B) |
| `open/tokyo-burst-russell-run` | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo (every photograph has its own page, first [05547](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_05547.jpg), last [05731](https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_05731.jpg)) | RuinDig/Yuki Uchida | CC BY 4.0 | `rus_360shove` (B), `rus_5050` (B), `rus_easy` (B), `rus_heel` (B), `rus_kf50` (B), `rus_tail` (B) |
| `open/vans-shop-riot-2014` | https://commons.wikimedia.org/wiki/File:Vans_Shop_Riot_2014_-_Czech_Rep._%26_Slovakia_-_Teaser.webm | Vans Europe | CC BY 3.0 | `vans_bs` (B) |
| `open/weekend-in-oregon` | https://commons.wikimedia.org/wiki/File:A_Weekend_In_Oregon.webm | Salomon Snowboards | CC BY 3.0 | `ore_air` (B), `ore_air3` (B), `ore_axle` (B), `ore_cope` (B), `ore_lip` (B), `ore_red` (B) |
| `real/commons-day-of-town-0096.webm` | https://commons.wikimedia.org/wiki/File:Day_of_the_Town_(2017-09-09)_-_Skateboarding_-_0096.webm | Zelio007 | CC BY-SA 4.0 | `dt96_axle` (B), `dt96_ride` (B), `dt96_spine` (B) |
| `real/commons-ilosaarirock-best-trick.webm` | https://commons.wikimedia.org/wiki/File:Ilosaarirock_Skateboarding_Competition-_Best_Trick.webm | Antti Makkonen | CC BY 3.0 | `ilo_h3` (B), `ilo_hm` (B), `ilo_j1_fall` (B), `ilo_j1_getup` (A), `ilo_j2_fall` (B), `ilo_j2_getup` (A), `ilo_j3_fall` (B), `ilo_j3_getup` (B), `ilo_nb_fall` (B), `ilo_nb_getup` (A), `ilo_nm` (B), `ilo_save` (C) |
| `real/commons-kenya.webm` | https://commons.wikimedia.org/wiki/File:Kenyan_skateboarding.webm | Drewperez1 | CC BY-SA 4.0 | `kenya_manual` (B), `kenya_push` (A) |
| `real/commons-paris-montage.webm` | https://commons.wikimedia.org/wiki/File:Skate_montage_from_Paris_-_Vimeo.webm | Dragos Hanciu | CC BY 3.0 | `pa2_easy` (B), `pa2_flip` (A), `pa2_fsnose` (B), `pa2_ntail` (B), `pa2_push` (B), `par_barrel1` (B), `par_barrel2` (A), `par_ledge_land` (B), `par_push2` (B), `par_static_ledge` (B) |
| `real/commons-tokyo-2023-a.webm` | https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_04183-04229_video.webm | RuinDig/Yuki Uchida | CC BY 4.0 | `tok_a` (B) |
| `real/commons-tokyo-2023-b.webm` | https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09322-09370_video.webm | RuinDig/Yuki Uchida | CC BY 4.0 | `tok_b_in` (C), `tok_b_out` (B), `tok_b_slide` (B) |
| `real/commons-tokyo-2023-c.webm` | https://commons.wikimedia.org/wiki/File:Skateboarding-Street-World-Championship-Tokyo-Japan-2023-12-17_09889-09972_video.webm | RuinDig/Yuki Uchida | CC BY 4.0 | `tok_c_grind` (B), `tok_c_in` (B), `tok_c_out` (B) |
| `tricks/commons-kickflip.ogv` | https://commons.wikimedia.org/wiki/File:Kickflip.ogv | Medvedev | CC BY-SA 3.0 | `kickflip_c` (A) |
| `tricks/commons-ollie-1.ogv` | https://commons.wikimedia.org/wiki/File:Ollie_1.ogv | Medvedev | CC BY-SA 3.0 | `ollie_c1` (A) |
| `tricks/commons-ollie-2.ogv` | https://commons.wikimedia.org/wiki/File:Ollie_2.ogv | Medvedev | CC BY-SA 3.0 | `ollie_c2` (A) |
| `tricks/commons-shove-it.webm` | https://commons.wikimedia.org/wiki/File:Shove_it.webm | TheContreOfficial | CC BY 3.0 | `shoveit_c` (B) |

## Downloaded and looked at, nothing taken

| footage | page | author | licence | what it is |
|---|---|---|---|---|
| `open/backside-flip-gif` | https://commons.wikimedia.org/wiki/File:Backsideflip.gif | Computer0001 | CC0 | Backside flip over a grate, small and dark; 19 pictures |
| `open/belfort-skatepark` | https://archive.org/details/2025-03-15-inaug-skatepark-belfort | Thomas Bresson | CC BY 4.0 | Opening of a skatepark: speeches, crowd, a little riding far off |
| `open/brc-trial` | https://archive.org/details/trialskatecolourcorrection | (no creator given; see the item page) | CC BY 3.0 | Colour test, black and white and red: indoors, ollies |
| `open/cruiser-board-tampere` | https://commons.wikimedia.org/wiki/File:Cruiser_Board,_Santaharjuntie_38,_Tampere,_in_April_27,_2018.webm | Mikael Maffei | CC BY 3.0 | Feet on a cruiser board from above; no body in it |
| `open/dusters-cruiser-gif` | https://commons.wikimedia.org/wiki/File:Dusters_Endless_Summer_cruiser.gif | Karldmartini | CC BY-SA 4.0 | A cruiser board turning round on white; no rider |
| `open/gurl-skater` | https://commons.wikimedia.org/wiki/File:Gurl_skater.webm | slappycuppycakes | CC BY 3.0 | Hippie jumps over rails, legs only |
| `open/hippy-flip-on-arms` | https://commons.wikimedia.org/wiki/File:Hippy_Flip_on_arms.webm | BoarderleinTV | CC BY 3.0 | Hippie jump over two people's arms, slowed down, against the light |
| `open/ilosaarirock-slalom` | https://commons.wikimedia.org/wiki/File:Ilosaarirock_Skateboarding_Competition-_Slalom.webm | Antti Makkonen | CC BY 3.0 | Slalom round a park; riders small |
| `open/jacky-wacky-flip-gif` | https://commons.wikimedia.org/wiki/File:Thomas_Dreschler_-_Jacky_Wacky_Flip.gif | Benutzer:Gnarkill1988 | Public domain | A flip trick over a kerb; 19 pictures shown two a second |
| `open/mexico-flip-010` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_010.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 5 photographs, shown 3 a second |
| `open/mexico-flip-040` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_040.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 5 photographs, shown 3 a second |
| `open/mexico-flip-060` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_060.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 6 photographs, shown 3 a second |
| `open/mexico-flip-070` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_070.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 6 photographs, shown 2 a second |
| `open/mexico-flip-080` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_080.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 6 photographs, shown 3 a second |
| `open/mexico-flip-090` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_090.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 7 photographs, shown 2 a second |
| `open/mexico-flip-120a` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Flip_-_120a.webm | Jarek Tuszyński | CC BY 4.0 | A flip trick on flat as 6 photographs, shown 3 a second |
| `open/mexico-ollie-030` | https://commons.wikimedia.org/wiki/File:Skateboarding_at_Mexico_City_-_Ollie_-_030.webm | Jarek Tuszyński | CC BY 4.0 | An ollie on flat as 6 photographs, shown 3 a second |
| `open/ollie-over-rail` | https://commons.wikimedia.org/wiki/File:Ollie_over_rail,_by_Mark_Donoher.ogv | Mark Donoher | CC BY 2.0 | Ollies over a rail, black and white, fisheye, riders small |
| `open/parcur-mexico` | https://commons.wikimedia.org/wiki/File:Personas_patinando_en_PARCUR.webm | ProtoplasmaKid | CC BY-SA 4.0 | A bowl from far off; riders very small |
| `open/polygoon-1978` | https://commons.wikimedia.org/wiki/File:Eerste_Nederlandse_skateboardbaan_geopend-32750.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl | Newsreel: first Dutch skateboard track |
| `open/polygoon-1980-b` | https://commons.wikimedia.org/wiki/File:Skateboardwedstrijden_Weeknummer_80-21_-_Open_Beelden_-_55958.ogv | Polygoon-Profilti (producent) / Nederlands Instituut voor Beeld en Geluid (beheerder) | CC BY-SA 3.0 nl | The same newsreel, another copy |
| `open/riding-the-board-gif` | https://commons.wikimedia.org/wiki/File:Riding_the_board.gif | Wouterdutoit | CC BY-SA 4.0 | Legs on an electric longboard |
| `open/scion-skate-park` | https://commons.wikimedia.org/wiki/File:A_day_skating_at_Scion_Skate_Park_in_Lewisville,_Texas.ogv | Youtube user Thatkidwhofilms | CC BY 3.0 | Park clips, fisheye, 7 s |
| `open/skate-la-paz` | https://commons.wikimedia.org/wiki/File:Skate_la_paz.webm | Jail ibañez | CC BY 4.0 | Portrait of riders in La Paz; little riding |
| `open/skate-park-practice-gif` | https://commons.wikimedia.org/wiki/File:Skate-Park-Practice.gif | Casanovan | Public domain | A jump off a ramp; 20 pictures |
| `open/skate-pilipinas-park` | https://commons.wikimedia.org/wiki/File:Skate_Pilipinas%E2%80%99_National_Park_Competition_-_24_August_2024.webm | Philippine Government - Radio Television Malacañang | Public domain | Report on a park contest: interviews, some bowl riding at 60 fps |
| `open/spot-laneta` | https://archive.org/details/polpenasSpotlaneta | pol penas | CC BY 2.5 | Promo by night: ollies, a stair set; dark |
| `open/tokyo-burst-c-check` | https://commons.wikimedia.org/wiki/Category:Skateboarding_Street_World_Championship_2023_Tokyo | RuinDig/Yuki Uchida | CC BY 4.0 | Small copies of photographs that film `real/commons-tokyo-2023-c.webm` is made of, to check their order |

## To keep in mind

- **BY-SA** (marked in the list of credits) asks that adaptations are shared under the same licence ("share-alike"). Whether a tracked motion curve is an adaptation of a film is a legal question I can't answer. To be safe keep BY-SA motion data under BY-SA and name it, or leave those cuts out: `credit.licence` in `moves.json` is there to filter by.
- **Internet Archive**: the licence is the uploader's own statement (`licenseurl` of the item). `brc-*` give no creator; name the title and the item.
- **PD-PhilippinesGov** (`skate-pilipinas-park`): use for profit may need the agency's approval. Not used.
- **PD-user-de** (`jacky-wacky-flip-gif`) and **PD-self** (`skate-park-practice-gif`): dedications by the makers. Not used.
- YouTube and Vimeo films on Commons carry the tag of somebody on Commons having checked the licence at the source (`LicenseReview`, `VimeoReview`, `YouTube CC-BY` in `licence_on_page` of `source.json`).
- **Names**: the photographer names the riders of the Tokyo pictures. None of this is an endorsement by them; CC BY does not give the right to use their names or likeness in the game.
- `tokyo-burst-c-check` was only used to see which photograph is where in film c.

## What was not found under an open licence

- smith
- lipslide
- a whole nosegrind (only the end of a backwards one)
- a noseslide of more than a quarter of a second
- mute and stalefish airs
- rock to fakie
- pumping in a large clear picture (the open film is small and from 1980)
- a manual on the back wheels seen from the side with both arms (the open one, `kenya_manual`, is from the side and behind)
- a big stair landing with a clean roll-away filmed at 24 pictures a second or more from the side (the ones at 50 end in a fall or a save)
- a roll-in or drop-in from standing on the deck
- an ollie, kickflip or flip-in grind filmed at more than 50 real pictures a second
