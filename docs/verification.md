# Verification plan and risk register

Created 2026-12-17 · Revised 2026-12-20 · Draft 0.4

The v0.1 headless checks run under `just verify`, including keyboard-driven tests of the two example scenes. `just screenshot` and `just export-play` run the pointer, rendering and export checks by script on a virtual display. The headless half of v0.2 runs there too: the convention checks, full hands and matches against fake ports, the concealed comparison, 300 generated hands and the V02 probe. `just test-random` runs 10,000 generated hands. The full-hand table, its rendered checks and the CI lanes for rendering and export are not built. The learner checks and a launch of the export by a person are still open.

## Toolchain checks

Follow the [development guide](tooling.md). Run these checks without MCP. V01 and V03 gate v0.1. V02, V04 and V05 gate v0.2. The spike runs none of them. `just setup`, `doctor`, `format`, `lint`, `check`, `check-typing`, `test`, `test-scenes`, `test-random`, `verify`, `play`, `play-hand`, `play-lesson`, `play-host`, `screenshot`, `export-linux` and `export-play` exist. V02 is `just check-typing`, part of `just verify` and so of the fast CI lane. It builds a scratch project with the real warning settings, so no disposable checkout is needed. V04 is the `rendered` CI lane and V05 the `export` lane. See [their status](#v04-and-v05-status).

| ID | Procedure | Required evidence |
|---|---|---|
| V01 | Bootstrap a clean checkout twice. Check exact pins, imports, templates and selected target. | Version manifest, successful import, no tracked changes or dependence on editor caches. |
| V02 | In a disposable checkout, load a temporary script under `addons/dealtales/` containing an untyped declaration. Run the same native validation as CI. Remove it and repeat. | The first run fails specifically on the type warning, the second passes. Confirm third-party add-ons remain excluded. |
| V03 | Run formatting checks, gdlint, native project validation and headless GdUnit4 fixture tests. During setup prove a deliberately failing assertion fails the job, then remove it. | A passing clean run, positive test count and machine-readable report. Import errors, failed tests and missing reports fail the job. |
| V04 | Use Scene Runner with rendering enabled. Capture Emily’s explanation, learner input, rejected 4♠ and each outcome. Compare the permitted observation before and after repeated reads. | Screenshots show legible cards, speaker and focus. Reading diagnostics leaves state unchanged. No input leaks through dialogue. |
| V05 | Inspect export contents and launch outside the editor. Complete both routes from restart without developer services. | Record target and build, William +13 and learner +13 in separate runs, and absence of test or MCP bridges. |

### V04 and V05 status

Both run in CI from v0.2, on every push to `main` and every pull request, beside the fast lane.

- **V04, rendered.** `just test-scenes` runs the scene suites of `tests/examples/` on an Xvfb display at 1280 by 720 with Mesa llvmpipe. `just screenshot` then plays eight scripted runs with real key and mouse events and saves about a hundred named checkpoints: the menu, the chooser with a refused combination, the lesson by both routes and both input methods, the host story, and a full hand with every hand open, with the other hands concealed, with a moon and as a two-hand match under changed rules. The checkpoints of a hand are the deal, the pass prompt, two and three cards chosen, the refused offer, the exchange, the received cards, the learner's turn, focus on the last card, a refused card, mid-trick, the collection of a trick, hearts broken, the score and a restart while a bot's card, caught through the `card_played` hook, is held in the air. A hand of thirteen, seven and one card is checked for cards whole on screen with a free index strip. Every scripted run must print exactly one display record at 1280 by 720, and `just test-scenes` fails on any engine error, warning or leak report, keeping the whole log as `engine.log` beside the report. The lane uploads the images. The lesson checkpoints still cover Emily's explanation, learner input, the rejected 4♠ and both outcomes, and state is compared before and after repeated reads. The procedure names GdUnit4's Scene Runner. The suites drive the scenes with real `InputEventKey` events through `ExampleDriver` instead, on the same display, because the runner's simulated pointer does not reach Simple Cards faithfully. The implementing agent looked at one image of every kind of checkpoint for legibility, clipping and overlap. No person has reviewed them and no baseline is compared automatically yet.
- **V05, export.** `just export-linux` builds the Linux x86_64 release export from the checked-in preset with templates fetched and checked through the manifest. It fails if the pack holds a file from `tests/`, `tools/`, `docs/` or GdUnit4, or lacks the menu, the hand table, the lesson, the host story or a license text. `just export-play` runs the same eight scripted runs in that binary, with the editor absent, and requires `template=true` from each. Both lesson routes end with William +13 and the learner +13, by pointer and by keyboard. Each full hand ends with the same `MatchResult` as `HeartsRunner`, and the open and the concealed run of one seed end the same. The lane uploads the pack listing, the play log and the screenshots.
- **Each lane can fail.** On 2026-12-20 two temporary branches were run through `workflow_dispatch` and then deleted. With the learner's hand made deaf to the pointer, run 50693526765 failed in `rendered` at the scripted runs and in `export` at the played export, while the headless lane passed. With `tests/` taken out of the export's exclude filter, run 50693529299 failed in `export` at the build, on the first test file found in the pack, while the other two lanes passed. Run 50692431808 is the first with all three lanes green.
- **What these do not show.** Sound is played into a dummy driver and has not been heard in CI. No person has played the exported build in these lanes. Only Linux x86_64 is built.

For failures, retain the smallest reproducible fixture, exact actions, tool versions, logs and relevant audience-safe captures. At MVP, run seeded full deals and compare fixed-resolution visual checkpoints with reviewed baselines. Investigate changed images before updating baselines.

## POC checks

- Load `hearts.last_club` through the same resource as the table. Check 16 distinct cards, two diamonds for William and one non-penalty singleton in his hand. Reset twice and compare with the unmodified resource.
- Run the fixture headlessly. Assert `create_void`, `preserve_low` and `discard_queen` for the three NPCs. Assert J♣, 9♣, the learner’s choice and Q♠ in order. Reject 4♠ and 8♥ separately and compare complete state before and after.
- With 5♣ expect William +13. With K♣ expect learner +13. All other score deltas are zero. Assert one cue, four captured cards and twelve cards left in hands.
- Give James 2♣ instead of 6♦ in a negative test. He must follow suit. Assert a forced play. Suppress both of William’s exposed-hand claims, that James is void in clubs and that he holds Q♠, along with the line that carries them, James’s queen line and the queen cue. This catches dialogue tied to turn numbers.
- Start the lesson. The objective line comes first, from the table, before William. It carries the heart and queen values of the session’s snapshot and raises every penalty card in the permitted view, K♥, 5♥, 8♥, Q♠ and 2♥ here. One advance clears them and William speaks. No card moves. Restart after advancing and assert the line is not repeated. Start a new session and assert it is. A concealed seat contributes no raised card.
- With the queen-value-7 copy, the objective line, the table’s reminder and the result explanation all read 7. Both routes end with the statement that points count against whoever takes them.
- Pause on Emily’s line. J♣, 3♣ and 9♣ stay marked and the state stays unchanged until advance. Confirm one advance cannot also play a learner card.
- Use keyboard alone to inspect all four learner cards and attempt an illegal play. Check names, focus and restriction text. Compare both valid selections with pointer runs. Hidden card labels must not disclose rank or suit.
- In v0.1, skip a line and double-click in the editor run and check for a single commit. At v0.2 repeat in the export, and also try a drag during speech and restart during an animation. Verify a single commit per turn and no stale highlights or cues. Done in `just export-play`: the lesson run double-presses a line, double-clicks a refused card, drags a learner card while James speaks and presses R while the led card is in the air. The full-hand run presses a card twice, drags one to the trick, skips to the learner's turn and restarts while a bot's card is in the air. After each, exactly one card has left the hand per turn, a drag has moved and played nothing, and a restart leaves an empty trick, no raised card, no effect and an empty cue ledger.
- At v0.2, compare a concealed run with identical choices and the same starting hands. Inspect lines, highlights and focus text for private details. Confirm hidden seats hold card backs. The headless part runs in `tests/play/hand_session_concealed_test.gd`: every card the session sends to either port must be one the learner has held or one already played. The same detector fires on an open run. The rendered part is `tests/examples/hand_concealed_test.gd` and the concealed run of `just screenshot`: at every learner turn of a whole hand, each hidden seat holds only Simple Cards `CardBack` nodes with no card data, no card node exists anywhere for a card the learner has not held and nobody has played, and no node name, label, tooltip, accessibility name or description under the table names such a card. The scan is shown to fire on an open table, on a caption that names a hidden card and on a described card back. Open and concealed runs of one seed record the same actions, totals and cue IDs. Both scans read `Card.card_data` and the `card_resource` of every drawn face, the copies an effect makes included, and are also taken with motion on while the deal, the exchange, a trick's sweep and a restart are in the air. The concealment is read from the setup the stage accepted and the ledger of known cards is emptied at every deal, so the hands of a concealed match are each scanned on their own, and the scan is shown to fire on a planted face.
- P10 is checked on whole payloads, not card arrays. `AudienceLog` writes out every field of every object a port receives, private fields and nested objects included. Four checks read it. No card appears before the learner could know it, with received cards counted as known only from the entry that shows the pass. No entry holds the seed, a deal's private ID or the deal sequence's state, and the same cards under another private ID give the same log. Two concealed deals that differ only in which opponent holds 2♣ give identical logs until the pass is shown. Two concealed runs that differ only in two hidden cards give identical logs up to the entry that first shows a different action. The same two metadata rules are checked on the scene: `tests/examples/hand_concealed_test.gd` writes out everything the session hands the table and the lines at every learner turn and finds no seed and no deal ID, and two concealed tables that differ only in which opponent holds 2♣ are given the same payloads and show the same words, with no leader and no turn marker, until the pass is shown. The concealed run of `just screenshot` checks the same at the pass prompt and after a refused pass. Seed display: while a hand is in play a concealed table must hold the word "Seed" nowhere in its audience-facing text, and the score panel must name the seed exactly once, which `hand_concealed_test.gd`, `hand_stage_test.gd` and the concealed scripted runs assert. An open table names it once in its facts during play and once more on the score panel.
- Run the session against fake ports with no plug-in loaded. Search `addons/dealtales/` for plug-in class names and fail on any match.
- Run the host example. Assert one result, the queen's recipient, the matching closing line and no session node left in the tree. Start the lesson a second time and assert a fresh cue ledger.

### Required rules checks

- **R01** — Preview every learner card. Expect two allowed clubs and two rejections with both clubs as evidence. Check James’s void permits every card before strategy selects Q♠. Compare pre/post state and legal sets across bot, UI and commit paths.
- **R02** — Verify the two club winners above. Replace James’s discard in a rules-only test with A♦. Neither the ace nor the queen can beat the winning club.
- **R03** — Check Q♠ costs 13 and a legal 2♥ discard costs 1 in separate runs. Use a test copy with queen value 7. Both score and displayed explanation must say 7 while the original session still scores 13.
- **R04** — Reject a missing resource, negative points and unknown revision. Edit the source after starting a session and verify the active snapshot is unchanged. Check typed declarations, warnings and signal payloads in project code. Reject an invalid adapter card ID without advancing play.

At v0.2, exercise first-trick restrictions with and without a non-penalty alternative. At v0.3, compare the summary and score before and after loading a save with changed installed defaults. Verify unsupported versions do not silently fall back.

### Convention checks

Added 2026-12-20 for the [complete convention](rules.md#the-complete-convention--v02). Each runs headlessly under `just verify`. A test that covers a check carries its ID in the test name.

| ID | Procedure |
|---|---|
| K01 | Deal the same seed twice and compare. Deal two seeds and expect different hands. Count 52 distinct cards, 13 a seat. Rebuild a deal from its recorded random state. |
| K02 | For hands 1 to 5 expect left, right, across, hold, left. Under `ALWAYS_LEFT` expect left every hand, and under `NONE` no pass. The pass size follows from the cycle: three, or none. Check each seat's three cards arrive at the right seat. Change one seat's choice and confirm no other seat's choice moves, since all were fixed first. Refuse two cards, four cards, a repeated card and a card not held, and compare state before and after. |
| K03 | The holder of 2♣ leads. Every other card in that hand is refused with 2♣ as evidence. |
| K04 | On the first trick give a void seat hearts, Q♠ and one plain card: only the plain card is legal. Give it nothing but hearts and Q♠: every card is legal. Repeat under `ANY_CARD`. On the second trick the restriction is gone. |
| K05 | Before a heart is played refuse a heart lead while another suit is held. Allow it for a leader with only hearts. Force Q♠ from a leader with hearts and Q♠ only. Discard Q♠ and confirm hearts stay unbroken, then repeat under `HEART_OR_QUEEN_PLAYED`. Discard a heart and confirm hearts may be led. Under `ANY_TIME` a heart may be led on the second trick with hearts unbroken. |
| K06 | Play whole hands. At every turn the legal set is non-empty, and a seat holding the led suit has only that suit legal. |
| K07 | Sum the points taken in a hand: thirteen times the heart value plus the queen value, 26 with the shipped values. |
| K08 | One seat takes all fourteen penalty cards: that seat scores 0 and the others 26 each. Thirteen hearts without Q♠ is no moon. Starting from 58/42/64/70 with the first seat shooting, expect 58/68/90/96. Under `SUBTRACT_FROM_SHOOTER` the shooter scores −26 and the others 0. |
| K09 | One hand, three hands and play to a target each end with exactly one result. A target match ends at the first hand that leaves a seat at or over it, and not before. |
| K10 | Two seats level on the lowest total are both listed and the tie fact is set. A sole low total lists one seat and no tie. |
| K11 | Each invalid setting in the [rules contract](rules.md#the-complete-convention--v02) is refused before a card is dealt and no port is called. A conflict names both settings. Every catalog value outside its range or enum is refused under its own setting ID. Every combination a chooser can build from the catalog is valid. |

## Full game and later checks

| Order | Risk | Evidence required to proceed |
|---|---|---|
| 1 | Snapshot drift | Resume from a hand-boundary snapshot. Compare scores, hand number, next deal, taught concepts and cue ledger. Leave mid-hand and confirm the same deal restarts. |
| 2 | Rules permit impossible states | Full Hearts fixtures and 10,000 generated legal histories preserve 52 unique cards, suit obligations and 26 raw penalty points before adjustments. Built in v0.2 as `just test-random`: run N picks one of 108 policy combinations, a deal and random or bot play. The check keeps its own account of the hand from the dealt cards and the ruleset's values, and the game must match it exactly: the seat to play, the whole legal set, each trick's winner and cost, each seat's cards, the raw points and the charged points. It calls none of the rule helpers under test. Three deliberate rule changes were each caught: a legal card left out, tricks won by rank alone, and a shooter charged with the rest. 10,000 runs passed on 2026-12-20 in 183 s. No history failed, so no regression fixture was needed. |
| 3 | Ordinary strategy sees hidden cards | Change only undisclosed cards in reachable deals. With matching views, memory and RNG, require identical ordinary actions, reasons and public cues. Include delayed reactions. Groundwork in v0.2: `tests/strategy/hidden_information_test.gd` does this for the three bots' plays and passes. The pairs are reachable: a played hand's actions are replayed on a deal with two cards the acting seat cannot know swapped, and the pair counts only if the rules accept every earlier action. Observations are compared field by field. Cues and delayed reactions join at v0.3. |
| 4 | Teachers invent reasons | Trace each claim to a rule, observation, deduction, preference or measured comparison. Human-review disagreements and misleading certainty. |
| 5 | Narrative cues misattribute luck | Run the matrix below. Check both emitted events and forbidden reactions. |
| 6 | Generalization costs exceed savings | Add Cassino captures, Cribbage cut enumeration and Gin meld fixtures. Record changes to the core API and effort per game before extracting shared abstractions. |
| 7 | Explanations interrupt play | Observe a learner trying a new deal unaided. Record misunderstood rules and repeated interruptions. Trim automatic dialogue first. |

At MVP, inspect the previous trick during a new turn and close it. Compare state, score, focus and event count before and after.

## Narrative regression matrix

Use these cases as the corresponding features arrive. Advanced assessments and other games are future checks.

| Fixture | Expected | Forbidden |
|---|---|---|
| Only legal card completes a moon shot | Special result | Standout decision based solely on the result |
| Cribbage player at 119 plays the only card that scores two immediately | Exact immediate-win assessment after checking every alternative | Claim other lines eventually lose |
| Strong estimated choice followed by unlucky draw | Retain original assessment with its uncertainty | Retroactive blunder label |
| Lucky starter changes the leader | Lead change if confirmed at scoring | Skill credit for drawing the starter |
| Gin undercut leaves same leader | Undercut | Lead change |
| Hearts fixture in event spec | One combined reaction to two facts | Duplicate relationship rewards |
| Private discard exposes a future threat | Private feedback where authorized | Public voice line, portrait change or sound that gives it away |
| Restart during speech | Initial fixture and fresh cue ledger | Stale callback advances a seat |
| Enter a tie then take a narrow lead | Tie, then lead if applicable | Major reversal from a zero-margin endpoint |

Record ruleset, seed, ordered actions, agent versions, observations and expected outputs in private test fixtures. Minimize failing histories into regression cases. Never put hidden test diagnostics into live dialogue payloads.
