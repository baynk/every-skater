# What players and skaters complain about

Research desk, 2026-11-25. **Evidence** is counted or quoted. **Proposal, Risk, Hurt and First to fix are my opinion.** Tags like [IGN] and [R4] are in the source list. Every quotation of four words or more was matched word for word against a saved copy (`research/check_quotes.py`).

## How far to trust this

- **Counts** come from Steam (English, PC, six games): all negative reviews, and positives for five. Keyword counts mislead, so I read 434 random reviews (fixed seed) and coded what each *complains about* (`coding_sample.py`). Sample A: 240 negative reviews. Sample B: 194 negative reviews that mention riding. For ramps and falls I read **every** THPS remake review that mentions them, good or bad.
- **Limits:** one coder; no console players. Sample B was picked by riding words, so it undercounts scoring, levels and tone. Intervals: about ±5 points on the 194, ±10 on the 62 THPS reviews.
- **Most anger is not about riding.** Sample A: missing content 40%, price 25%, goals 17%, online/DRM 17%. Only 16-46% of negative reviews, by game, mention riding.
- **Not read** because they refuse automated access: Reddit, ResetEra, SLAP, GameFAQs, EA forums, Metacritic user reviews. Nothing below rests on them except the exploit line marked unverified.

## Ranking

Score = mean of the two shares × hurt (1-5). Rerun with `coding_sample.py rank`. With every hurt set equal, the same four stay on top.

| # | Complaint | THPS remakes (62) | All six (194) | Hurt | Score |
|---|---|---|---|---|---|
| 1 | Ramps, transfers, levelling out | 23% | 15% | 5 | 95 |
| 2 | Stopped or slowed for no good reason | 18% | 15% | 4 | 66 |
| 3 | Inputs missed or misread | 10% | 11% | 5 | 51 |
| 4 | Levels, goals, timer that don't fit | 18% | 15% | 3 | 49 |
| 5 | Unfair or unexplained falls | 8% | 10% | 5 | 45 |
| 6 | Grinds: snap, drop, refuse | 3% | 9% | 5 | 31 |
| 7 | Body and feet | 5% | 13% | 3 | 27 |
| 8 | Falls with no weight; restart | 10% | 7% | 3 | 25 |
| 9 | Scoring | 6% | 4% | 4 | 21 |
| 10 | Camera | 5% | 5% | 4 | 20 |
| 11 | Weightless board, identical landings | 2% | 8% | 4 | 19 |
| 12 | Presentation | 8% | 10% | 2 | 18 |

### 1. Ramps, transfers, levelling out
**Evidence.** Same mechanic, two results: of THPS 1+2 reviews that mention ramps or transfers, 3 of 18 complain; of THPS 3+4 reviews, 28 of 33, including 9 of 14 from people who recommend it. "you'll spine or hip transfer into.. well nothing" [R1]. "just has about an 80% chance to just send you back down into the QP you were trying to level out of" [R2]. skate.: "definitely jankiness present in the transition skating" [IGN]; EA on holding up to air out: "it wasn't behaving very reliably" [EA5]. Skater XL: "you magnetically attach to the coping like 50% of the time" [R3]. *Sources: 54 reviewers, 5 publications [IGN, INV1, GB1, AV, POLY], EA.* **Against:** 11 of the 18 praise having transfers. Fix, don't cut.
**Proposal.** Decide at the lip, never in the air (your sim already does): stick forward from 0.15 s before to 0.10 s after means over or out; neutral means the same wall. Then ballistic flight, no retargeting. If forward would reach nothing rideable, it does nothing. Help ≤12° of yaw. Wheels landing within 8 cm of a lip roll over it. Bot: every lip, 5 speeds, 9 angles; no landing over 0.35 m from the arc.
**Risk.** Beginners hang up or land on the deck.

### 2. Stopped or slowed for no good reason
**Evidence.** "slightly clip the curve, and instantly bail" [R2]; "as soon as you wallie you collide with something invisible above you" [R4], and from another player "there is an object blocking above on structures" [R5]. "anywhere near the flat edge and you STOP DEAD????" [R6]. "a ground seam in Stadium caused skaters to float and forced unwanted bails" [EA6]. Reverse: "Grinding accelerates player to max speed, regardless of approach speed." [R7] *Sources: 40 reviews, 2 publications [GT, SN1], EA, Iron Galaxy.*
**Proposal.** Edges ≤0.19 m never stop you (sim: yes). Walls cost only the speed into them (82% kept at 35°). Clutter under 5 cm has no collision. Nothing solid within 2.2 m above a wallride line. Every obstacle has 1.2 s of clear run-out. Sweep a 0.25 m grid, 16 directions, 3 speeds: every stop needs a visible cause.
**Risk.** Feels on rails or bare; keep visual clutter, drop its collision.

### 3. Inputs missed or misread
**Evidence.** "Special tricks input is absolutely inconsistent, I end up inputting other specials half of the time" [R4]. "Manual into a grind is a total gamble" [R8]. skate.: "it would force me into a grind when i was trying to manual" [R9]; EA still works to "reduce accidental Impossibles" [EA6]. Skatesterre: "inconsistent timing, responsiveness issues" [SN1]. Measured in 2008: Proving Ground 8/60 s, EA Skate 10/60 s [WEST]. *Sources: 28 reviews, SN1, WEST, EA.* **Against:** THPS 3+4's feel is praised even in angry reviews: "fluid, responsive, and tight" (451 upvotes) [R10]. A bar, not a gap.
**Proposal.** One press, one result: no double taps or two-direction specials. Buffer 0.12 s; holds begun in the air count. Same result at 30, 60 and 120 fps. **Watch LOCK:** grind, manual, stall and wallride on one key is where skate. gets this complaint. An edge should beat the flat only if the arc crosses it inside the lock envelope; test 1,000 landings beside kerbs.
**Risk.** Fewer tricks; depth must come from hold length, speed and angle.

### 4. Levels, goals and timer that don't fit
**Evidence.** "Some of these levels are simply too big and not designed with two-minute career sessions in mind." [INV2] The opposite: "The maps are too compact and narrow" [R11]. skate.: "tiny maps with spots that lead into dead stops. 0 flow" [R12]. "Goals where players must collect a certain number of items can feel a little aimless" [INV2]. Six remake reviews miss the old set-your-own restart. *Sources: 89 coded reviews, 5 publications [INV2, PCG, KOT, VG, TG2].* **Against:** the clock itself "adds just enough tension" [KOT]; THPS 3+4's anger is about lost missions.
**Proposal.** No collecting. From anywhere, the next obstacle is ≤3 s away at cruise. Clockless practice with a drop-your-own marker.
**Risk.** Less to do; the line count must carry the hour.

### 5. Unfair or unexplained falls
**Evidence.** Session: "Touch a wall at super slow speed? Ragdoll." [R13]; "why do I keep bailing for no reason" [R14]. The opposite, Skater XL: "glued to the board" [R15]. Critic: "your character will constantly fall even when he wasn't supposed to" [WTM]. A player asks "if instead of automatically falling down the character could stumble a little and then stay on his feet" [R16]. In THPS 3+4, 11 of 29 reviews that mention falls. *Sources: 34 reviewers, 2 publications [WTM, GT], EA.* **The target,** on THPS 1+2: "every bail really feels like you could've saved it" [R17].
**Proposal.** Below 2.5 m/s into the thing, never a fall (hand or foot down); to about 5, a stumble that ends the line, banks it without the multiplier and keeps 40% speed; above, a slam. (Sim: slam at 3.4 low, 5.2 wall, no stumble.) Show the cause in three or four words. Bot: no fall under 2.5 m/s, none without a cause.
**Risk.** Too soft; a stumble must always pay less than landing.

### 6. Grinds
**Evidence.** "considerably too sticky by default" [IGN]; "Even if you turn it down to 0, the game still insists on some sort of magnetism." [R18]; THPS5 lets you "glom on to practically any nearby rail" [GI1]. The reverse: "kicking the player off early or into bad spots" [IG]; "bumped out of grinds, especially when going fast" [EA6]. THPS 3+4: "plenty of grinds that lead to walls" [R19]; one rail, "If you don't grind, you can skate right thru it." [R20] *Sources: 18 reviews, 4 publications [IGN, GI1, GT, NBC], EA, Iron Galaxy.* **Against:** EA lengthened grind help in September [EA6]; many want it.
**Proposal.** Forgive time, not distance: sideways correction ≤ 0.1 s × your sideways speed + 0.05 m, cap 0.35 m, only while LOCK is held, finished before contact. (`AIM_MAX_OFF` is 0.50 m; 6 m/s at 30° needs 0.35.) Only a jump, a lost balance or the end finishes it, and every end points at something.
**Risk.** Feels strict; tune on the ±0.1 s replays.

### 7. Body and feet
**Evidence.** Session: "the player model looks robotic and lifeless" [GG]; "your skater's feet pass straight through their board" [TG1]. skate.: "the animation of the skaters is stiff and generic. you can't pick a skating style anymore" [R21]. Its mods [RS]: animation packs with 57,948, 29,285 and 26,058 downloads. *Sources: 34 reviews, 3 publications [GG, TG1, IGN], EA, mods.*
**Proposal.** Planted feet slip ≤1 cm; three catches and four landings per trick, chosen by state.
**Risk.** Cost. Match it; not a first.

### 8. Falls with no weight; restart
**Evidence.** In the THPS remakes the complaint is not lost time (1 review) but the faked fall: 21 of 61 reviews that mention falls. "being a weird glitchy VHS rewind thing" [R22]; "I really wish they'd just animate you getting up when you bail." [R23] skate.: "Even falling off your skateboard lacks any consequence" [INV1]. Too long: Session's "next 6 seconds ragdolling on the floor" [R24]. Mods [RS]: Board Break 207,716, Road Rash wounds 108,613. *Sources: 38 reviewers, 4 publications [IGN, INV1, SN1, SN2], mods.* **Against:** one player likes "warping you back on your feet after a bail keep up momentum" [R25]; critics like a mistake hurting.
**Proposal.** Physics slam, then a real get-up where he lies: light 0.9 s, heavy 1.8 s. POP skips it: a hard film cut, no effect, to safe ground behind the fall, already rolling. Clock never stops. Clothes and board scuff for the run. Restart: one held button, rolling in 0.5 s.
**Risk.** Falling as a teleport; never place him ahead of the fall.

### 9. Scoring
**Evidence.** Players rarely complain (12 reviews); this ranks on your brief. Record lines "allow them to continue combos indefinitely" [PREV]; one ran 37 minutes. Mashing manual tricks: "it takes roughly ten seconds to add 15 moves to your multiplier" [PCN]. In 2002: "This combo actually goes infinitely" [FAQ]. "It's just score mashing by touching objects and manipulating ridiculous combos." [R26] *Sources: 12 reviews, 5 publications or guides.* **Against:** OlliOlli World: "This game punishes you for doing combos." [R27]
**Proposal.** Multiplier +1 only for an obstacle new to this combo. Tricks add base; a repeated trick or obstacle pays 100/60/30/10% within a run. Landing ×1.0/0.7/0.4. Manuals and reverts link but add no multiplier. Six seconds inside a 10 m circle stops growth. After the horn, only the current air, grind or manual finishes. Never subtract; show why ("again ×0.3").
**Risk.** Opaque.

### 10. Camera
**Evidence.** Low cameras hide landings. Session's developers: "core camera issues since launch, making it harder to consistently land your tricks & lines" [GB3]. Skate Story: "The camera is low and offset, making it tricky to aim for grind rails and the like" and "the game made me feel unwell" [GR]. High ones look dull: "things look quite bland" [VG2]. Yet a low-camera mod has 29,259 downloads, a filmer 18,453 [RS]. *Sources: 12 reviews, 4 publications [GB3, GR, VG2, KOT], EA, mods.*
**Proposal.** Low, but skater **and** predicted landing in frame for ≥95% of air frames. Horizon within 3°, no shake, ≤120°/s; rises above coping on vert. One higher option.
**Risk.** Lips hide landings; sickness.

### 11. Weightless board, identical landings
**Evidence.** skate.: "The board has no weight to it… sterile, perfectly clean, identical landings" [T1]. "Needs more sketchy animations and more sense of gravity and weight" [R28]. THPS 3+4: "Way too floaty in all the wrong ways." [R29] A mod sells "dozens of procedural Sketchy reactions including one-foot saves" [RS2]. *Sources: 21 reviews, 2 threads, mods.*
**Proposal.** 9.81 m/s² (sim: yes). Clean, absorbed, sketchy, slam: each with its own pose, sound and pay.
**Risk.** Less air time, so flips must finish in about 0.5 s.

### 12. Presentation
**Evidence.** "Everyone you meet in this game feels like a theater kid improvising as a serial Linkedin poster." [AFT] "It feels fake because it looks fake." [IGN] "Taco Bell adverts plastered on every level" [R30]. THPS 1+2 "feels too clean, not grimy enough" [R31]. *Sources: 62 coded reviews, 6 publications [AFT, IGN, JENK, POLY, INV1, GI1].*
**Proposal.** No voices, adverts or slogans; worn materials; score, line and clock only; rolling ≤2 s after start.
**Risk.** "sorely lacking a personality of its own" [SN1]: place, style and music must supply it.

## First to fix

1. **Ramps that go where they point** (1). The main rival got worse; EA is still patching.
2. **Falls that are fair, named, heavy and quick** (5+8). Remakes rewind, sims flop, skate. shrugs.
3. **Nothing stops you without a visible reason, proven by sweep** (2). One small level makes it possible.
4. **A score a bot could not loop** (9).
5. **A low camera that still shows the landing** (10). Most visible in side-by-side clips; least certain.

Match rather than lead: inputs, grinds, feet, sound. I found nobody who does the five; I can't prove nobody does.

## What skaters add

- Too much ollie: "not a whole lot to do on flatground or small curbs and ledges if you do not ollie" [AV]; "Skater XL always wants you to ollie into a trick." [VICE] Pay kerbs, wallies, no-complies.
- Transition is neglected [AV, POLY].
- Too clean: "smoother surfaces and very little realism in wear and tear" [POLY].
- Tone: "Fortnite-esque graphics, grating rhetoric choices" [JENK].
- A pro vert skater, games against skating: "They don't relate at all." [MEL]

## Also asked

- **Learning wall:** 18 of 120 sim reviews, 0 of 62 THPS.
- **Manuals:** 5 of 194.
- **Sound:** 1 of 434 coded rows. "Skate absolutely nails its sounds." [IGN] That is the bar.
- **Music:** missing songs, not chopped ones.
- **Looks:** "The lighting system is very muddy." [R32]; "a little overly shiny; standard Unreal Engine 4/5 look" [R33].
- **Performance:** 21 reviews; Session's developers blame frame-rate settings for gameplay bugs [GB3].
- **UI:** "please move the photo option away from restart run" [R34].

## Name: Tailrace

Steam, App Store, itch.io and web search, 2026-11-25; **not** a trademark search. No game, skate brand, shop or park called Tailrace. Near hits: iOS "Tail Race" (2022, ball runner, no ratings); an itch.io music track, "Tailrace Medley". Usable.

Free alternatives: **Headrace, Penstock** (an unrelated iOS app is PenStock), **Forebay, Bywash, Stilling Basin, Runaway Speed** (a turbine spinning with no load). Avoid Freeboard (Freebord makes boards), Spillway, Drawdown, Tailwater.

Setting: skate.'s Isle of Grom advertises "expanded spillways, tunnels, multiple parks, megaramp" [EA7]. Keep yours visibly a power station.

## Exploits for the bot

**Loops:** air + revert + manual between two ramps [FAQ]; closed circuits with grind and manual time kept short [PREV]; never landing on purpose [PREV]; one combo outliving the clock [TAS].
**Multiplier padding:** flatland tricks mashed in a manual, on a rail or in a lip stall [PCN]; switching grinds or stalls [THG]; pivots, wallplants, standing manual at the start to fill the meter [THUG]; wallride + wallie [FAQ].
**Base:** specials + spins (540 triples it) + boneless [PCN].
**Input:** mashing the buffer [T2]; double tap firing a trick without its animation [R35]; sticks released to auto-land [R15].
**Physics:** revert after a grind for speed, chained footplants [EA5]; grinding to top speed [R7]; ragdoll faster than skating [CC].
**Rules:** score before the start, sketchy landings counted as clean [EA6].
**Search index only, unverified:** grab held to touchdown, trickless big air, grab-to-caveman, handplant doubling, tricks counted twice, marker return counted as air.
**Mine, untested:** LOCK held all run; ping-pong on one quarter; re-locking the same edge or lip; one gap repeated; fall or restart as teleport; final manual held past the horn.

## Sources

Publications and developers
- [AFT] Aftermath, L. Plunkett, 2025-09-22, https://aftermath.site/ea-skate-review-impressions
- [AV] AV Club, C. Henry (skater), 2020-08-04, https://www.avclub.com/skater-xl-review
- [CC] ccstartup, 2025-09-17, https://ccstartup.com/blog/2025/09/17/skate-players-find-flopping-is-faster-than-actual-skateboarding
- [EA5] skate. 0.31.5 notes, 2026-07-20, https://www.ea.com/games/skate/skate/news/update-031-5
- [EA6] skate. 0.32.0 notes, 2026-09-07, https://www.ea.com/games/skate/skate/news/update-032-0 ; also 0.30.2 (2026-03-23), 0.30.5 (2026-04-13), 0.31.1 (2026-06-01), same path
- [EA7] https://www.ea.com/en/games/skate/skate/news/welcome-to-san-vansterdam
- [FAQ] THPS3 Sick Score FAQ, H. Rahman, 2002-07-28, https://www.video-games-museum.com/en/faqs/Playstation/29332-Tony-Hawks-Pro-Skater-3.pdf
- [GB1] GamingBolt THPS 3+4, 2025-07-14, https://gamingbolt.com/tony-hawks-pro-skater-3-4-review-obligatory-homage
- [GB3] GamingBolt on Session's update, 2025-06-25, https://gamingbolt.com/session-skate-sim-brings-overhaul-to-camera-more-fluid-gameplay-in-latest-update
- [GG] GameGrin, M. Crewe, 2022-10-05, https://www.gamegrin.com/reviews/session-skate-sim-review/
- [GI1] Game Informer THPS5, 2015-10-02, https://gameinformer.com/games/tony_hawks_pro_skater_5/b/playstation4/archive/2015/10/02/game-informer-tony-hawks-pro-skater-5-review ; also THPS 3+4, 2025-07-07, https://gameinformer.com/review/tony-hawks-pro-skater-3-4/skating-it-safe
- [GR] GamesRadar Skate Story, 2025-12-08, https://www.gamesradar.com/games/action/skate-story-review/
- [GT] GamingTrend THPS5, 2015-10-05, https://gamingtrend.com/reviews/tony-hawks-pro-skater-5-review/
- [IG] Iron Galaxy THPS 3+4 patch 2.0, 2025-08-20, https://www.irongalaxystudios.com/blog-posts/tony-hawks-tm-pro-skater-tm-3-4-patch-2-0
- [IGN] IGN skate., 2025-09-24, https://www.ign.com/articles/skate-early-access-review
- [INV1] Inverse skate., 2025-09-30, https://www.inverse.com/gaming/skate-is-the-reboot-the-series-needed-save-for-a-few-annoyances
- [INV2] Inverse THPS 3+4, 2025-07-11, https://www.inverse.com/gaming/tony-hawk-pro-skater-3-4-review
- [JENK] Jenkem, B. Komins, 2025-10-20, https://www.jenkemmag.com/home/2025/10/20/can-a-video-game-create-a-new-generation-of-skateboarders/
- [KOT] Kotaku THPS 3+4, Z. Zwiezen, 2025-07-11, https://kotaku.com/thps-3-4-tony-hawk-pro-skater-review-is-it-good-levels-1851786124
- [MEL] MEL, 2020-06-28, https://melmagazine.com/en-us/story/best-skateboard-video-games
- [NBC] Notebookcheck, 2025-09-18, https://www.notebookcheck.net/Skate-sees-early-access-fans-praise-gameplay-but-slam-live-service-missing-game-modes-and-broken-trick-system.1117349.0.html
- [PCG] PC Gamer THPS 3+4, 2025-07-11, https://www.pcgamer.com/games/sports/i-wouldve-loved-tony-hawk-pro-skater-3-4-a-lot-more-if-it-hadnt-made-the-mistake-of-rolling-out-time-limits-for-every-level
- [PCN] PCGamesN, 2025-07-11, https://www.pcgamesn.com/tony-hawks-pro-skater-3-and-4/easy-high-scores
- [POLY] The Poly Post, B. Bocanegra, 2025-10-21, https://thepolypost.com/sports/2025/10/21/review-skate-needs-to-focus-on-core-skateboarding-rather-than-trends/
- [PREV] Kotaku interviews prevzzy, 2020-09-14, https://kotaku.com/we-asked-a-tony-hawk-s-pro-skater-pro-how-to-combo-like-1845052154
- [RS] Thunderstore downloads for ReSkate, snapshot 2026-11-25 (summed over versions, so updates inflate them), `reskate_mods.py`, https://thunderstore.io/c/reskate/ ; [RS2] https://thunderstore.io/c/reskate/p/Ninel/Absorb_and_Balance/
- [SN1] Shacknews Skatesterre, L. White, 2026-08-13, https://www.shacknews.com/article/150340/skatesterre-review-score
- [SN2] Shacknews Session, 2022-09-28, https://www.shacknews.com/article/132464/session-skate-sim-review
- [T1] Steam thread, skate., 2026-07-19, https://steamcommunity.com/app/3354750/discussions/0/572669961863024849/ ; also 2025-09-17, https://steamcommunity.com/app/3354750/discussions/0/592908590021373065/
- [T2] Steam thread, THPS 1+2, 2024-02-22, https://steamcommunity.com/app/2395210/discussions/0/4340977379961158894/
- [TAS] TASVideos, 2007-01-11, https://tasvideos.org/Forum/Posts/145752
- [TG1] Tom's Guide Session, 2022-10-15, https://www.tomsguide.com/opinion/session-is-the-perfect-stopgap-until-skate-4-if-you-can-handle-the-learning-curve
- [TG2] Tom's Guide skate., 2025-09-17, https://www.tomsguide.com/gaming/ive-waited-15-years-for-a-new-skate-game-heres-my-verdict-on-skate-4-after-playing-more-than-20-hours
- [THG] Tony Hawk Guide, https://tonyhawkguide.com/tips.html
- [THUG] THUG guide, https://www.supercheats.com/playstation2/walkthroughs/tonyhawksunderground-walkthrough02.txt
- [VG] VideoGamer Proving Ground, 2007, https://www.videogamer.com/reviews/tony-hawks-proving-ground-review/
- [VG2] VideoGamer Skate 3, https://www.videogamer.com/reviews/skate-3-review/
- [VICE] Vice, C. Kunzelman, 2020-08-03, https://www.vice.com/en/article/skater-xl-review/
- [WEST] M. West, 2008-05-30, https://cowboyprogramming.com/2008/05/30/measuring-responsiveness-in-video-games/
- [WTM] WayTooManyGames Skater XL, 2021-01-15, https://waytoomany.games/2021/01/15/review-skater-xl

Steam reviews: `https://steamcommunity.com/profiles/<id>/recommended/<app>/`. Apps: THPS 1+2 2395210, THPS 3+4 2545710, Session 861650, Skater XL 962730, skate. 3354750, OlliOlli World 1190170. "+" marks a review that recommends the game.

| Ref | Game | Profile id | Date | Hours |
|---|---|---|---|---|
| R1 | THPS 3+4 + | 76561197987906597 | 2025-08-22 | 11 |
| R2 | THPS 3+4 | 76561198083257816 | 2025-07-15 | 6 |
| R3 | Skater XL | 76561198034297555 | 2020-07-30 | 4 |
| R4 | THPS 3+4 | 76561197992688243 | 2025-07-19 | 39 |
| R5 | THPS 3+4 + | 76561197972752703 | 2025-07-14 | 6 |
| R6 | Skater XL | 76561198843057448 | 2020-08-01 | 11 |
| R7 | THPS 1+2 | 76561198080611536 | 2025-05-31 | 0 |
| R8 | THPS 3+4 | 76561198286647948 | 2025-08-20 | 13 |
| R9 | skate. | 76561198255235492 | 2025-09-23 | 5 |
| R10 | THPS 3+4 | 76561198018892249 | 2025-07-12 | 0 |
| R11 | THPS 3+4 | 76561198129155713 | 2026-04-28 | 7 |
| R12 | skate. | 76561198342349509 | 2026-07-06 | 4 |
| R13 | Session | 76561198146396750 | 2026-04-17 | 0 |
| R14 | Session | 76561197971448104 | 2023-04-12 | 14 |
| R15 | Skater XL | 76561198002193898 | 2020-08-13 | 1 |
| R16 | Skater XL | 76561198118298274 | 2020-03-26 | 1 |
| R17 | THPS 1+2 + | 76561198045650621 | 2023-10-06 | 10 |
| R18 | skate. | 76561198251174760 | 2025-09-17 | 64 |
| R19 | THPS 3+4 | 76561198119543665 | 2025-07-11 | 4 |
| R20 | THPS 3+4 + | 76561198008819965 | 2025-07-18 | 20 |
| R21 | skate. | 76561198042800886 | 2025-09-25 | 20 |
| R22 | THPS 3+4 + | 76561198023430257 | 2025-07-09 | 1 |
| R23 | THPS 3+4 + | 76561198283218773 | 2025-07-17 | 12 |
| R24 | Session | 76561198088694551 | 2024-02-20 | 22 |
| R25 | THPS 1+2 + | 76561197983962655 | 2025-03-03 | 31 |
| R26 | THPS 1+2 | 76561198021881378 | 2023-10-09 | 37 |
| R27 | OlliOlli World | 76561197995653238 | 2024-04-04 | 4 |
| R28 | skate. | 76561198407368623 | 2025-09-18 | 15 |
| R29 | THPS 3+4 | 76561198074081350 | 2025-07-12 | 0 |
| R30 | THPS 3+4 | 76561198039196983 | 2025-08-20 | 17 |
| R31 | THPS 1+2 + | 76561197969489829 | 2024-10-21 | 2 |
| R32 | skate. | 76561198034577153 | 2025-11-19 | 58 |
| R33 | THPS 3+4 + | 76561198084570437 | 2025-07-11 | 3 |
| R34 | THPS 3+4 | 76561199046923696 | 2025-07-12 | 9 |
| R35 | THPS 3+4 | 76561198141981156 | 2025-08-21 | 37 |
