# Delivery plan

Created 2026-12-18 · Revised 2026-12-23 · v0.1 to v0.4 built · not yet shown to a learner

Three questions, in order of how likely each is to end the project.

1. **Is it worth playing?** Earlier mini-game prototypes were not fun. Nothing else matters until one person wants another trick.
2. **Can a host story use it?** DealTales exists to be a piece of a visual novel. A lesson has to start from a host and hand a result back.
3. **Is it correct?** Rules, hidden information and repeatable builds. Important, well understood and cheap to defer.

The milestones follow that order. Version labels are targets.

## v0.0 • Throwaway spike

Two sittings at most. Work on a branch that is never merged. No CI, no lint, no tests, no export, no typed-warning gate.

- [x] Install Godot 4.8, [Simple Cards v2](https://github.com/twdoor/simple-cards-v-2) and [Dialogue Manager 4](https://github.com/nathanhoad/godot_dialogue_manager) by hand. Write down the versions that worked and anything Simple Cards does differently on 4.8, since it is documented for 4.7.2 or newer.
- [x] Hardcode the [sixteen-card fixture](teaching.md) in one script. Four `CardHand` containers face up, one trick area.
- [x] Show a line in a balloon while the cards it mentions are raised. Advance with one key or click. Then move the card.
- [x] Let the learner play either club with keyboard or pointer. Refuse the other two cards with the rule text.
- [x] Show who took the queen and the 13 points. Restart.
- [ ] Watch one person who does not know Hearts play it twice. Do not explain anything.

**Exit** — Answer four questions in a short note under `docs/`. The [spike notes](spike-notes.md) answer 3 and 4. Questions 1 and 2 wait for the learner sitting, and the branch `spike/v0.0` is kept locally until then.

1. Could they say why the king took 13 points and why James could discard?
2. Did they ask to play again or to see the next trick, unprompted?
3. What fought you in Simple Cards and Dialogue Manager? Focus, input ownership, highlighting, layout.
4. Which parts of this plan did the spike make wrong?

If the answer to 2 is no, redesign the lesson before writing v0.1 code. Delete the spike branch either way.

## v0.1.0 • One teaching trick, started by a host

Use the fixture and the [v0.1 acceptance checks](requirements.md). Build in this order.

- [x] Choose the engine. Pin Godot 4.8.x if GdUnit4 has a tagged release that lists it and the spike found no Simple Cards problem. Otherwise pin 4.7.2 and record what blocked 4.8. Pinned 4.7.2 with GdUnit4 v6.2.3. The [manifest](../dependencies.toml) records why.
- [x] Pin Godot, Simple Cards, Dialogue Manager and GdUnit4 by exact version or commit in a short manifest. Provide `just setup`, `just verify` and `just play` only. See [tooling](tooling.md). `just play-host`, `just screenshot`, `just export-linux` and `just export-play` arrived early, because the scenes could not be checked on this machine without a scripted rendered run.
- [x] Implement the [typed Hearts ruleset](rules.md), the fixed mid-hand state, follow-suit validation, winner and penalties in typed GDScript with no scene dependencies. Exercise both learner choices and illegal input headlessly.
- [x] Add ordered strategy rules that return the chosen card and reason together. Share one [teaching resource](teaching.md) between the example and the tests. The lesson scene and the tests both load `HeartsFixture.LAST_CLUB_PATH`.
- [x] Define the two [presentation ports](architecture.md#adr-007--two-ports-no-plug-in-in-the-add-on), `TableView` and `LinePresenter`. Test the session against fakes of both.
- [x] Write the Simple Cards table adapter and the balloon presenter under `examples/`. The add-on itself imports neither plug-in. Card faces are drawn in the engine. No deck art is shipped.
- [x] Sequence each lesson step. Raise the evidence, present the line, wait for the learner to advance, then commit once. Ignore duplicate and stale callbacks by step ID.
- [x] Give each card a readable name, playability and restriction text. Keyboard focus comes from Simple Cards. Confirm it follows the same validator as the pointer. The text comes from `HeartsRuleText` and shows in a caption beside the learner’s hand and in the accessibility name and description. Not yet checked with a screen reader.
- [x] Resolve the trick, show the score delta and emit one `queen_taken` cue. Restart from the fixture.
- [x] **Host handshake.** A second example scene plays three host lines, starts the lesson, receives the typed result, and says a different closing line depending on who took the queen. `just play-host` runs it.
- [ ] Launch one desktop export by hand and play both routes. `just export-linux` builds it and `just export-play` played both routes and the host story in it by script on a virtual display. A person has not launched it yet.
- [ ] Observe a new learner. Record what they could explain and whether they wanted to continue.

**Exit** — P01–P09, R01–R04, I01, F01, V01 and V03 pass. If either plug-in needs a fork, the port is the boundary. Replace that adapter and record why.

No deck generator, full hand, saves, branching, concealed play, teacher queries, rendered CI, export CI, LLM or native build in this milestone.

## v0.2.0 • One playable hand, hardened

Started 2026-12-20 by the owner's decision after playing v0.1. The learner sitting, F01, has not happened and stays open. The [convention](rules.md#the-complete-convention--v02) was settled and written down before any full-hand code.

- [x] Extend the typed resource to one complete four-player variant with source links and original wording. Settle first-trick exceptions, moon scoring and ties before coding edge cases. By the owner's direction every policy is an independent, validated value and several have more than one from the start. See [toggling policies](rules.md#toggling-policies).
- [x] Add deterministic deals, passing left/right/across/hold, the opening 2♣, hearts breaking, thirteen tricks, hand scoring and moon adjustment.
- [x] Play a complete hand against three legal bots. The host chooses the length before dealing, either one hand, a fixed number of hands or play to a score. One hand is the default and the unit everything else is tested on. `HandSession` plays hands and matches through the two ports, and `HeartsRunner` plays them with no port. `examples/play/` is the table a person plays at: the pass, thirteen tricks, the score and the next hand, by keyboard or pointer. For a fixed seed and the learner's recorded actions the scene's `MatchResult` equals the runner's: under the standard rules and four changed sets in the headless scene tests, and under the standard rules and one changed set in the rendered runs and in the export. Only scripted runs have played it. No person has yet.
- [x] Give the example project a main menu and a settings chooser built from `HeartsSettings.catalog()`, so the owner can try each variant. Added 2026-12-20. `examples/menu/` is the main scene. The chooser names no setting: a setting added to a test catalog gets a row. Length, seed and speed sit beside the rules. Choices are held in memory for the run. Since 2026-12-21 visibility is not a row of the chooser: the menu has one entry for a normal hand, with the other hands face down, and one for a hand with every hand face up.
- [x] Select open or concealed play before dealing. Preserve ordinary decisions when changing presentation. P10 moves here. Visibility is chosen at setup, bots decide from a seat view only and a concealed run sends no hidden card to a port. The concealed table shows card backs with a count and is scanned at every turn for a hidden card as a node or in any text. See [the POC checks](verification.md#poc-checks).
- [x] Add the checks deferred from v0.1. V02 warning coverage, V04 rendered scene checks, V05 export in CI, plus rapid-click, skip and restart-during-animation tests in the export. V02 is `just check-typing`, in `just verify` and the fast lane. V04 is the `rendered` lane and V05 the `export` lane. See [their status](verification.md#v04-and-v05-status).
- [x] Run the full-deal checks in [verification](verification.md) and retain reproducible failing deals. `just test-random` runs 10,000 generated hands and `just verify` runs 300. None has failed, so there is no retained deal yet. A failure prints its run number, ruleset, deal and actions.

**Exit** — A desktop player can complete a hand in either mode. The UI and headless runner agree on scores. V01–V05 pass in CI.

## v0.3.0 • Teaching MVP

- [x] Show the active rules with examples, timely explanations, legal highlights and optional commentary. Cover passing, following suit, trick winners, penalties, breaking hearts and moon scoring. Author the reference by hand for the one shipped ruleset and read point values from the snapshot.
- [x] Differentiate casual, positional and card-tracking strategies. Teach voids, preserving low cards and queen protection as opportunities arise. Suppress repetitive commentary.
- [x] Count the authored lines before writing them. Reasons × characters × contexts is the content bill for this milestone. Cut characters or contexts until the count is one you will actually write.
- [x] Keep the initial deal and accepted plays for the current hand. Show the previous trick with its winner and penalties without changing current play.
- [x] Deliver factual reactions to the queen, a moon shot and a lead change. Gate stronger judgments on evidence. Decided 2026-12-20: characters praise the learner, and only for a play the exact [standout judge](narrative-events.md#the-standout-judge--v03) accepts.
- [x] **Hand boundaries.** Hand the host a small snapshot after each completed hand. Leaving mid-hand restarts that hand from its recorded deal. No mid-hand save format. `HandSession.hand_completed` delivers a `HandBoundary` and `HandSetup.resuming` goes on from it. The second host story, `examples/host/host_hand.tscn`, stores one as plain data and resumes from it.
- [ ] Add seeded invariant runs and reviewed screenshot baselines. Keep complexity reports advisory. The seeded runs are built. Fourteen baselines are kept under `tests/baselines/` and compared by `just baselines`. **A person has not reviewed them**, so the box stays open: look at each image and sign `tests/baselines/REVIEW.toml`.
- [ ] Verify the [MVP requirements](requirements.md) and watch a learner play a fresh deal without external instructions. Every row but F02 has an automated check, listed in [verification](verification.md). F02 needs a learner, and nobody has been watched.

**Headless half built 2026-12-20.** The add-on now holds the three profiles, the reason catalogue with factual fallback text, the teaching planner and its commentary levels, the cues for hearts broken, the moon, the lead, ties and reversals, the previous-trick view, the snapshot with resume, and the rules reference as typed data. The [content bill](content-bill.md) is counted and the owner chose the moderate size, 23 authored reason lines, plus nine praise lines, three for each bot. The standout judge, its `standout_play` cue and the planner's praise request are built headless.

**Example half built 2026-12-21.** The full-hand table now shows all of it: lines in a balloon with the speaker named and marked, the 32 authored lines in three tones, the commentary level in the settings and during play, skip, the last trick, the rules page from the menu and the table, and a second host story that plays a hand between two beats, stores the snapshot and resumes from it. The exported build is played by script through a hand at full commentary and held to the headless runner. The version is 0.3.0. Three things still need a person: a review of the screenshot baselines, a launch of the export by hand, and a learner playing a fresh deal (F02). The exit below is not met until then.

**Exit** — All MVP checks pass in a packaged desktop build. Document remaining issues, whether learners can explain a legal restriction and apply a tactic on a new deal, and whether they chose to play a second hand.

## Four games • v0.4

The owner asked on 2026-12-22 for the rest of Hearts and the remaining games. Built 2026-12-23:

- [x] **Cassino, Cribbage and Gin Rummy** as whole matches against any of the three characters, with lessons, advice, reasons, praise, a rules page and options. See [the three games](duel-games.md).
- [x] **A front door** with the four games, their results and a place to go on from. It is the main scene. The Hearts menu is one step in.
- [x] **Hearts** gains advice on request, a look back at all thirteen tricks of a scored hand, three named rule sets, settings that last, and matches that go on another day.
- [x] Hold the rules of the three games against a source. Done 2026-12-23 against Pagat, [row by row](duel-games.md#conventions).
- [x] **One look for every table**: a room, the other players behind the table, a pack that deals, cards that rise and turn, and voices with the hands face down. Drawn from five mock-ups after a panel of eight agent reviews. See [ADR 009](architecture.md#adr-009--stay-flat-and-extend-our-own-card-layer) and [the panel](verification.md#the-review-panel--v04).
- [x] **Techniques that layer** for the three new games, with weights, reasons and a way to add more. See [ADR 010](architecture.md#adr-010--techniques-that-add-up).
- [x] **A random teaching trick** every time. See [ADR 011](architecture.md#adr-011--a-new-teaching-trick-every-time).
- [x] **One skin resource** for cards, characters, room and names, with a second look as an example. See [ADR 012](architecture.md#adr-012--one-resource-for-the-look).
- [x] **A story around a two-player game.** The third host story, `examples/host/host_duel.tscn`, plays a match of Cribbage over an evening, keeps it as plain data between deals and goes on another day. See [how a host does it](using-it.md#a-two-player-match-in-a-story).
- [x] **A pause at every table.** Esc offers Resume, Settings, Rules and Leave with the game stopped, and dealing a begun hand again asks first.
- [x] **One settings page.** Guided, Standard and Clean set how much every table helps, with a switch for each helper, beside sound, motion and speed. See [how a host sets it](using-it.md#decide-how-much-the-table-helps).
- [x] **Practice in discarding.** Gin has a page of discards out of real deals, with a hint, Emily's choice and the reason between the two cards. See [how it chooses them](duel-games.md#practicing-discards).
- [ ] Watch a person learn a game they do not know. Nothing here has been tried by a learner.

**Exit** — The checks of [v0.4](requirements.md#four-games--v040) pass in a packaged build and the open point is closed.

## After v0.4

**What is left needs a person.** Every open box on this page asks for one: watch somebody play, launch the export by hand, or look at the baselines and sign them. Two may hold code up afterwards. The baseline comparison becomes a gate in CI once `REVIEW.toml` is signed, and a learner's trouble decides what to change next.

House-rule comparisons stay deferred. Named presets came in v0.4. Toggleable policies and the example project's settings chooser moved into v0.2 on 2026-12-20 at the owner's request. Hearts still has no mid-hand save. Revisit mid-hand saves, branches, deeper comparison and adaptive teachers only with a demonstrated need. See [the Rust decision](architecture.md) for performance escalation.

## Dependency decisions • 2026-12-19

| Layer | Chosen | Why | Passed over |
|---|---|---|---|
| Cards | Simple Cards v2, MIT, 2.15 | `Card` is a `BaseButton`, so keyboard focus and activation are native. 2D controls sit inside story UI without a viewport bridge. Ships `CardBack` and a visibility-filtered table snapshot. | Card3D 4.0, a rewrite released 2026-12-16 with pointer and touch input only. Card Framework 1.4.0, no keyboard handling. |
| Lines | Dialogue Manager 4, MIT, 4.3.0 | Stateless. The game asks for a line and renders it, so a host story and a lesson cannot fight over one global timeline. | Dialogic 2, still alpha, one autoload with one current timeline that `start()` replaces. |
| Rules | Our own typed GDScript | No add-on found covers trick-taking games. Existing logic add-ons target battlers and deckbuilders. | Rust through GDExtension. See ADR 001. |

Neither plug-in was run during this review. The spike is the test.

**Engine.** Godot 4.8 reached stable on 2026-12-10 and has no patch release yet. Dialogue Manager's project is already on 4.8. GdUnit4's tagged 6.2.x line lists Godot 4.5 through 4.7.1, and its unreleased 7.0.0 lists a 4.8 dev snapshot only. The spike needs no test framework, so it runs on 4.8. The v0.1 pin waits on GdUnit4. As it turned out the rule could not choose, since no tagged GdUnit4 lists 4.7.2 either. A [smoke run on both engines](spike-notes.md#engine-pin-for-v01) decided it: 4.7.2 with GdUnit4 v6.2.3.
