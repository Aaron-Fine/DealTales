# Architecture decisions

Created 2026-12-17 · Revised 2026-12-21 · Draft 0.4

These decisions supersede the December 17 dual-host and Rust-first proposals and the December 18 Card3D and Dialogic pairing. Integration feasibility remains unverified until the [spike](plan.md).

## ADR 001 • Godot only, typed GDScript first

Keep Hearts state, rules and strategies in scene-independent RefCounted classes. Use explicit types, stable card IDs and isolated per-session collections. Keep authored definitions separate from mutable runtime state. Run rules headlessly. Start with one concrete game and extract shared code as reuse appears.

**Rust escape hatch.** Keep expensive evaluators callable with plain inputs and results. Profile a representative exported build if a preview misses 2 ms or routine decisions exceed 50 ms repeatedly. These are investigation targets. Optimize the algorithm first. Only introduce a narrow optional GDExtension if a measured bottleneck remains and a benchmark demonstrates material improvement. Require result parity on fixtures and a functioning GDScript fallback. No Rust tooling or accelerator API in the POC.

## ADR 002 • One decision, two audiences

Choose visibility at setup. Each agent sees its hand and permitted history, never the other hands. Select the action and record its reason first. Face-up commentary may then reference visible cards to explain a consequence. It cannot change the decision. Concealed mode suppresses private reasons, highlights and reactions. Never expose undealt cards or pending passes. Freeze all pass selections before distributing incoming cards.

Two rules follow, both found in review of v0.2 and both tested.

- **Audience identity is not replay identity.** A seeded deal can be dealt again from its seed, so anything that names the seed names every hand. The seed, the deal's ID such as `hearts.seed.42/hand1` and the state of the deal sequence are private. They live on the `HeartsDeal`, in the game and in the `MatchResult` the host receives at the end. Everything an audience may be given, in either visibility mode, carries the public hand ID instead: the match ID and the hand number, `hearts.match/hand1`, or a scenario's own ID. That covers table snapshots, observations, line payloads and cue IDs. A cue ID stays unique within a match, and a host that runs several matches gives each a `match_id`. The example table follows the same rule on screen: with hands concealed it shows no seed and no other replay identity while a hand is in play, and names the seed only on the hand-end and match-end panel ("Seed N", so the deal can be replayed) and on the host-side settings screen. With hands open the seed may also stand in the table's facts panel, since it names nothing the audience cannot already see.
- **No leader while seats pass.** The opening leader is whoever holds 2♣ after the exchange. Until the exchange is shown nobody may know who that is, so the round does not work it out and a snapshot says `has_leader` is false. On a hand with no pass the leader is public from the first view.

The general form: in a concealed match, what the audience is given is a function of what the learner may know, which is their own cards, the cards they received once the pass is shown, and the cards played so far. Nothing derived from a hidden card belongs in an audience payload, a hash included.

## ADR 003 • One state owner

The session owns turn order, cards, scoring and accepted actions. The table view displays zones and highlights and reports intent. The line presenter delivers authored lines and signals completion. Neither decides legality or advances a trick independently. See ADR 007 for the two ports.

For an NPC, select once, lock table input, highlight evidence, run the line, then commit the validated action once. For the learner, accept input only on their turn. Reject illegal input without mutation, restore any displaced visuals and explain the restriction. Animate accepted actions, settle the trick and trigger one result line. Re-enable input only when ready. Ignore duplicate callbacks by session and step ID. Restart invalidates outstanding callbacks and rebuilds the table.

Save only between hands. After each completed hand, give the host a snapshot with the resolved rules, schema, ruleset and implementation versions, scores, hand number, random state, visibility, taught concepts and consumed cue IDs. Keep the current hand's deal order so that leaving mid-hand restarts the same hand. Mid-hand save and resume is deferred.

## ADR 004 • Separate fact, assessment and dialogue

Rules report facts and violations. A strategy returns a card, a reason ID and supporting card IDs. The teaching layer checks visibility and selects an authored line. Narrative events follow committed results. Writers control tone. Missing lines fall back to factual feedback or silence. See [narrative events](narrative-events.md).

## ADR 005 • One interaction path

Build card descriptions from the permitted view and rule validation. For example, “Four of spades. Cannot play. Follow clubs.” Concealed opponents expose only a card back. Keyboard focus and click use the same action validator. Keep focus distinct from teaching highlights. Drag is not an input path: the pinned Simple Cards can start a drag but only a one-card `CardSlot` detects a drop, so the table adapter turns dragging off ([spike notes](spike-notes.md#simple-cards)). A later drag gesture must report through the same port call as a click.

A lesson step displays the relevant cards and line together. Wait for explicit advance, consume the input once, then release the highlights and animate. Do not let the same press select a card. The optional concealed run omits private steps. The MVP can reuse the accepted action log for a read-only last-trick view.

## ADR 006 • Typed rules, shared evaluation

Adopt the [Hearts rules contract](rules.md) starting in the POC. Store selected conventions in a typed Godot Resource and execute them in typed GDScript. Every enforced rule has a stable ID linked to its source and checks. The session validates and snapshots the effective rules. One side-effect-free evaluation explains permitted and rejected moves to the AI and presentation. Only commit mutates play. The MVP displays the active convention and saves its resolved values.

Keep the types concrete through domain code and project signals. Validate dynamic data at the edges. Avoid a generic rules language, global mutable settings and duplicate legality checks in either adapter.

## ADR 007 • Two ports, no plug-in in the add-on

The Rust-first proposal was too large, but its separation of game from presentation was right. Keep that separation inside Godot. Code under `addons/dealtales/` references no third-party plug-in. It talks to presentation through two small typed interfaces.

| Port | The session asks it to | It reports back |
|---|---|---|
| `TableView` | Show a permitted view of the table. Raise or clear highlights on given cards. Enable or lock learner input. Animate one committed play. Clear the trick. | The card the learner wants to play, and completion of an animation, each tagged with the step ID it answers. |
| `LinePresenter` | Present one line, given a speaker, a line key and typed arguments. Dismiss it. | That the learner advanced, tagged with the step ID. |

The first adapters live under `examples/`.

- **Table.** Simple Cards v2. One `CardHand` per seat and a container for the trick. `Card` is a `BaseButton`, so focus and activation need no custom input code. Concealed seats hold `CardBack` nodes. A real card is never instantiated for a hand the audience may not see.
- **Lines.** A small balloon scene that resolves a line key through Dialogue Manager 4 and shows speaker and text. The plan was to start from the add-on's example balloon. That did not hold. The example balloon takes focus, swallows unhandled input and runs the whole conversation itself, while the presenter needs one line at a time on the session's step ([spike notes](spike-notes.md#dialogue-manager)). `examples/shared/balloon/` is our own small scene. Highlights come from the session's step, never from tags in the dialogue file, so a line cannot reveal a card the visibility check withheld.

A host story supplies its own `LinePresenter` when it wants lessons to appear in its own text box. Nothing in the session changes.

**Starting and finishing.** The host creates a session from a scenario or a deal, a ruleset, a visibility mode, a length and an optional hand-boundary snapshot. It receives one typed result when play ends. Seats, score deltas, cue IDs and the next snapshot. The session holds no global state. Two lessons in one host run share nothing unless the host passes a snapshot.

Test the session against fakes of both ports. If a plug-in fails the spike or a later upgrade, replace its adapter and leave the session alone.

**As built in v0.1.** The classes are under `addons/dealtales/lesson/`. Each file documents its own contract.

- `TableView` and `LinePresenter` are abstract `RefCounted` classes. An adapter extends one and holds its own nodes, so the add-on stays free of scene types. A port reports back through `report_card_chosen`, `report_play_animated` and `report_advanced`.
- `LessonSession.new(table, lines)`, then `start(fixture)`. It returns a `SetupReport` and touches no port when the fixture or ruleset is invalid. `finished(result: LessonResult)` fires once per run. `restart()` and `close()` complete the surface.
- The one-trick lesson takes a `HeartsFixture`, which carries its ruleset. Visibility mode, length and the hand-boundary snapshot join `start` with the features that need them.
- Step IDs are unique across every session that shares a port. Each port remembers the highest ID it has seen and a session starts above it, so a callback meant for a closed session cannot match a later one. The session holds no global state for this.
- A port may call back, restart or close the session from inside any request. The session takes a new step ID before calling out and stops the interrupted work if the step is no longer current. `LessonObservation.Phase.BUSY` is the phase between steps.
- The session states the objective before the first turn when the fixture lists `hearts.objective`. The line key is `intro_objective`, the phase is `LessonObservation.Phase.INTRO_LINE` and the point values travel as `LessonLine.heart_points` and `queen_points`. `TableSnapshot.penalty_cards()` picks the cards to raise from the permitted view. The session remembers the concepts the learner has advanced past, so a restart does not repeat them.
- `RuleResult` is immutable. Prompts, refusals and results carry the led suit as `LessonLine.led_suit`.
- A learner prompt stays up while the table takes input, so `LessonLine.awaits_advance` tells the presenter whether an advance is expected.
- The domain card type is `PlayingCard`. Simple Cards already owns the global class names `Card` and `CardPile`.
- `LessonSession.observe()` returns the typed `LessonObservation` described in the [tooling guide](tooling.md#observing-the-lesson).

**The callback contract.** v0.1 taught these rules and v0.2 keeps them. Every adapter and every session follows them.

- A step ID is opaque to a port. The port stores the ID a request came with and hands the same ID back in the report that answers it. It never invents, compares or reuses one.
- Step IDs are unique per port across every session that has used it. A session starts above the highest ID either of its ports has seen.
- Any port call may re-enter. From inside any request a port may report, restart the session or close it. The session takes its new step ID before it calls out, and after every call it checks that the step is still current before it does anything else. `note_step_id()`, the bookkeeping call with which a full-hand session registers a step, is a port call like any other: `HandSession` sets its step and phase before it makes the call and checks afterwards, so a port that closes or restarts the session from inside it is obeyed. After a learner's pass the session first has the ports let go of the input and only then makes the exchange, so a port that reads `observe()` from inside `lock_input()`, `dismiss()` or `clear_highlights()` still sees the hand as dealt and no leader. `animate_pass()` is the first call that shows the exchange.
- Restart and close are legal at any moment: before start, during input, during an animation or a line, at the result and after it. Restart replays the current hand from its recorded deal. Close locks input, clears highlights, dismisses the line, disconnects from both ports and leaves nothing behind.
- A report for a step that is no longer current, a duplicate report and a report in the wrong phase are ignored. They change nothing. A report is judged when it arrives and again when its turn comes. One that arrives before its request is open is dropped, even if it carries the step ID that request is about to use.
- A port that answers before its request returns is allowed. The hand session queues its own follow-up work, so synchronous ports play a whole match without nesting one turn inside another.

**As built in v0.2, the headless half.** Rules and deals stay under `addons/dealtales/hearts/`, bots under `strategy/`, and everything about playing a hand under `play/`.

- `HandSession` is a sibling of `LessonSession`, not a generalisation of it. The lesson is one authored trick with a line for every seat's turn, and 44 tests pin its exact port calls. A hand has a pass, thirteen tricks, quiet bots, scoring and more hands to follow. The two share the ports, `LessonLine`, `TableSnapshot`, `NarrativeCue`, the rules and the step discipline. The lesson stays a shipped example.
- All game logic sits in the port-free `HeartsGame`. `HandSession` drives it through the ports and `HeartsRunner` drives it with none, so the table and the headless run cannot disagree on a score. H01 will compare an export with the runner.
- **Starting.** `HandSetup.seeded(ruleset, seed, visibility, length)`, `HandSetup.from_deal(ruleset, deal, visibility)` or `HandSetup.from_fixture(fixture, visibility)`. `HandSession.new(table, lines).start(setup)` returns a `SetupReport` and touches no port when anything is invalid. A scenario is one hand. A valid report carries the rules snapshot and the game plays under that snapshot alone. A fixture's ruleset is the only one a fixture setup has, a deal and its setup must agree on the hand number, and `match_id` names the match to the audience.
- **Finishing.** `finished(result: MatchResult)` fires once per run: seats, a `HandRecord` per hand (deal, ordered accepted actions, tricks, score, cues), totals, score deltas, winners, the tie fact, cue IDs and a `HandBoundary`. The boundary is a placeholder for v0.3's snapshot: next hand number, totals, the deal sequence's state, ruleset ID and revision, setting keys, visibility and consumed cue IDs. Nothing saves or resumes from it yet.
- **Table port.** `HandTableView` extends `TableView`, so v0.1 adapters compile unchanged. It adds `enable_pass_input(step_id, request: PassRequest)`, `animate_pass(step_id, view: PassView)`, `collect_trick(step_id, trick: TrickResult, view: TableSnapshot)` and `show_scores(board: ScoreBoard)`, and reports through `report_pass_chosen(step_id, card_ids)`, `report_pass_animated(step_id)` and `report_trick_collected(step_id)`. `LinePresenter` is unchanged. New line keys carry `pass_request`, `pass_result` or `score_board`.
- **Visibility.** `Hearts.Visibility.OPEN` or `CONCEALED` is chosen at setup and changes presentation only. The example project’s UI calls concealed “face down”, the normal hand of its menu, and open “face up”. Every view the ports receive is built by `TableSnapshot.audience_view`. `TableSnapshot.has_leader` is false while seats pass. `HandObservation` is filtered the same way and holds nothing derived from a hidden card. `HandSession.state_digest()` is the private hash a host or a test uses to tell whether anything changed. A concealed seat is a `TableSeatView` with `face_up` false, a `card_count` and no cards. `PassView` shows the learner's side of the exchange and, concealed, nothing of the others'.
- **Seat views.** A bot receives a `SeatObservation`: its own hand, the public trick and history, its own side of the pass and its legal results. The type has no field for another hand. Changing only cards a seat cannot see leaves its decision and reason identical.
- **Pass flow.** The bots' passes are fixed first. The learner is prompted and offers cards. A refused offer changes nothing and input stays open on the same step. The refusal line repeats only those offered cards the learner really holds. An accepted one completes the exchange, which is then animated. On a hold hand, or under `pass_cycle = NONE`, play starts at once.
- **Lines.** A full hand speaks only as the table: prompts, refusals, a short line per trick, and the score. Bots play without a line. Commentary, cues beyond `queen_taken` and the rules reference are v0.3.
- **Measured** on 2026-12-20, headless, one desktop core: a legal preview of a 13-card hand takes 0.05 ms on average and 0.74 ms at worst, a bot's play 0.10 ms and 1.4 ms, a bot's pass 0.16 ms and 0.66 ms, over 100 hands. ADR 001's thresholds for investigation are 2 ms and 50 ms. Nothing was optimised.

**As built in v0.3, the headless half.** Teaching lives under `addons/dealtales/teaching/`. The full-hand table of the example project speaks through it.

- **ADR 004 as built.** Fact, assessment and dialogue are three types. The fact is a `RuleResult`, a `PlayDecision` or a `NarrativeCue`. The decision to speak is a `TeachingRequest` from the side-effect-free `TeachingPlanner`. The words are a `LessonLine` with a key, a speaker, typed arguments, the cards to raise and factual fallback text. One cue carries skill credit: `standout_play`, raised by the exact `StandoutJudge` for the learner's plays. See [teaching](teaching.md) and [narrative events](narrative-events.md).
- **Setup additions.** `HandSetup.profiles`, `commentary`, `introduced_concepts`, `cue_thresholds`, `consumed_cue_ids`, `praise_voices`, `praise_count` and `praise_last`. The defaults are every seat casual, commentary off and the score thresholds off. The standout threshold is 3 by default, so a default match now raises `standout_play` cues. They add no port call.
- **Session additions.** `set_commentary(level)`, `commentary()`, `skip_to_learner()`, `introduced_concepts()`, `previous_trick()`, `rules_reference()`, `boundary()`, and the signals `cues_released(beat)` and `hand_completed(boundary)`. A teaching line is presented in the new phase `TEACHING_LINE` and answered with the presenter's `report_advanced`. The ports are unchanged.
- **The snapshot.** `HandBoundary` is the host's record of a match between hands: schema 2, implementation version, resolved rule values, match ID, seed, length, starting totals, totals, hands played, first and next hand number, the next deal's random state, visibility, profiles, commentary level, introduced concepts, consumed cue IDs, the last sole leader, each seat's deepest deficit, the three cue thresholds, the praise variations per bot, the praise limit per hand, the praise lines said, those said in the hand in play and each bot's last variation. Schema 1 was the first draft of v0.3 and gained fields while it was built. No host ever stored one, so there is no migration: a schema 1 snapshot is refused whole as `SNAPSHOT_UNKNOWN_SCHEMA`, like any other number. From schema 2 on, a change to the fields is a new schema number. The reader checks each field on its own and then the fields against each other: whether the match is over by its own length, hands played and totals; the next hand's number against the first and the hands played; totals that equal the starting totals before a hand and have since grown by a full hand or a moon for each hand played; a sole leader that matches the totals; deepest margins no better than the present ones; the first deal's random state against the seed; and the praise record against its own limits. A contradiction is `SNAPSHOT_INVALID` with the field named. **A snapshot is not tamper-proof.** These checks find damage and mistakes. They do not prove that the match was played, and a host that must trust a stored match signs or guards it itself. Numbers are read exactly: a value with any fraction is refused. Every number stays below 2^31 so that it survives a text format that reads numbers as floats, and the seed, which may be any 64-bit integer, is stored as decimal text. `to_data()` and `HandBoundary.from_data()` are the only place plain data crosses into the add-on, and every field is checked there. `HandSetup.resuming(boundary)` goes on with the same next deal. No file format is defined.
- **ADR 002 and the snapshot.** The snapshot names the seed and the random state of the next deal, so it is the host's alone. It leaves the session only through `hand_completed`, `boundary()` and `MatchResult.boundary`, never through a port, and a test searches everything the ports received for both.
- **Incompatibility.** Another schema is refused whole as `SNAPSHOT_UNKNOWN_SCHEMA`. A damaged field is `SNAPSHOT_INVALID` with the field named. An unknown ruleset, revision or policy value is refused by the ruleset's own checks. A finished match is `SNAPSHOT_MATCH_OVER` and a match with no seed `SNAPSHOT_NOT_RESUMABLE`. Whether a match is finished is worked out from its length, hands played and totals, and a `match_over` flag that disagrees is `SNAPSHOT_INVALID`. Nothing is repaired or defaulted. A snapshot of another implementation version is restored from its own values, and so is one written before the installed defaults changed.
- **Mid-hand.** There is no mid-hand save. `boundary()` during a hand is the start of that hand, so resuming deals it again from the same state. The cues that hand had already handed out are in the ledger and are not fresh a second time. A cue raised and not yet handed out is not in it.
- **Previous trick.** `previous_trick()` returns a read-only `TrickView`: the plays in order, the winner, the cost, the rule reason of each play and, with hands open, each bot's own reason. The rule reason is `HeartsRules.played_reason`, worked out from the card and the public state of the trick with no hand read, so two deals that differ only in unseen cards give the same view and fingerprint.
- **Rules reference.** `HeartsRulesReference.entries(snapshot)` returns up to eleven `RuleReferenceEntry` records in the order a hand meets them, each with wording that reads the active values and a typed `RuleExample` worked out by `HeartsRules` under the same snapshot. A complete ruleset gives all eleven. A policy the snapshot leaves unset has no entry, so a scenario such as `hearts.last_club` lists only the rules it plays under, and `HandSession.rules_reference()` leaves out the deal for a scenario. The match-end example shows totals whole hands can leave under the rules in play.
- **Parity.** `HeartsRunner` takes the same setup, profiles and snapshot and collects `boundaries`. A hand record's fingerprint holds every field of its cues, and the runner and the session are compared on results, cue IDs and the snapshot after every hand. `just test-random` plays every twentieth run twice, straight through and from a stored snapshot.
- **Measured** on 2026-12-20, headless, one desktop core, 100 hands per profile: a casual play decision takes 0.09 ms on average and 0.29 ms at worst, a positional one 0.11 ms and 0.34 ms, a card-tracking one 0.16 ms and 0.57 ms. A pass takes 0.10 to 0.14 ms and 0.27 ms at worst. The planner's calls around one play take 0.03 ms and 0.20 ms at worst. Building the rules reference takes 1.4 ms and writing, storing and reading a snapshot 0.13 ms. ADR 001's thresholds are 2 ms and 50 ms. Nothing was optimised.

## ADR 008 • A pulled session for two-player games

**Decision (2026-12-23).** Cassino, Cribbage and Gin Rummy share `DuelSession`. The scene asks `next()` for one `DuelBeat` at a time and shows it in its own time. When `next()` returns null the session waits for `offer(move)` or `deal_next()`. There is no port and no callback.

**Why not the two ports of ADR 007.** Hearts pushes requests with step IDs and must refuse stale, duplicate and early reports. With one learner, one opponent and no overlapping work, a scene that asks for the next thing needs none of that. A scene that stops asking stops the match. Hearts keeps its ports: two host stories and the lesson depend on them.

**What is shared and what is not.** Shared: setup, options, session, beats, lines, reactions, lessons, the judge's shape and the runner. Not shared: legality, scoring, views, strategies and judges, one set per game. Nothing was extracted from the Hearts code except cards, dealing, the commentary levels and the rules-page records.

**Kept from the earlier decisions.** One evaluation answers legality, feedback and the bots. A side decides from a view that cannot name a hidden card. The seed is the host's. The add-on names no plug-in.

**The example's store.** `FrontStore` under `examples/front/` writes one JSON file, `user://dealtales.json`, schema 1: options, the helpers switched off, results, lessons given, the Hearts settings, a Hearts `HandBoundary` between two hands, and the two-player deal in play. The add-on still writes nothing. A field that cannot be read is dropped and the rest is kept. A stored Hearts match that `HandSetup.validate` refuses is dropped whole. Whole numbers are written as marked text by `WholeNumbers`, since a JSON number cannot hold the 64 bits of a random state.

## ADR 009 • Stay flat, and extend our own card layer

**Decision (2026-12-23).** The tables stay two-dimensional. Hearts and the lesson keep Simple Cards. The two-player tables use `DuelCard`, `DuelField` and `DuelSpot` of the example project, which gained what they lacked: a pack on the table, cards that rise and cast a shadow in flight, a turn in perspective when a card is shown, and hands held in an arc. [Card3D](https://github.com/tdecker91/Card3D) was read and measured and is not used.

**Why not Card3D.** It gives real perspective and lighting. It has no keyboard focus and nothing for assistive tools, and both are requirements here. The tables would have to be rewritten, by an estimate some 2,000 lines, and its drag-and-drop model does not match a game where a card is chosen and confirmed. On the software renderer that CI uses a small 3D table took about 323 ms a frame against 16 ms for the flat one, so the scripted runs would not be practical. On a graphics card the speed would not matter.

**What the look comes from instead.** A room drawn behind the table (`TableRoom`), the other players sitting in it (`Sitter`), lamplight on the cloth and cards with height. These are shapes and shaders, so there is no picture to license.

**Cost.** The room makes a frame about half as dear again on the software renderer, 36 ms against 25 ms for the Hearts table. It is drawn anew each frame though it does not move. Bake it into a texture if that ever matters.

**Look again** when a game needs the player to look around the table, or when Card3D gains keyboard focus.

## ADR 010 • Techniques that add up

**Decision (2026-12-23).** The two-player characters play by utility. A `DuelProfile` is a weighted list of `DuelTechnique`s, each of which values every legal move in points of the game, and `DuelPlanner` plays the move with the highest sum.

**Why not ordered rules as in Hearts.** In Hearts the first rule that applies decides, and that works because the rules seldom pull against each other. In these games they do. A Cassino build that is worth taking may also leave a sweep, and the cards that count most at cribbage may fill the other side's crib. An order can only let one of them win. A sum can weigh them.

**The reason stays honest.** The planner asks which technique changed the move: it leaves out the topmost, then the next. The first whose absence gives another move explains it. When none does, the lowest with something to say speaks. No reason is made up afterwards.

**Adaptive.** `matters()` scales a technique by the state of the match, such as holes left to 121. A host may pass a profile of its own in `DuelSetup.opponent_profile`. Profiles are immutable, so a changed copy cannot alter a match under way.

**Cost.** Weights need measuring, and several techniques make no difference that a few hundred matches can show. `just bench-techniques` is the measure. Hearts keeps its ordered rules.

## ADR 011 • A new teaching trick every time

**Decision (2026-12-23).** The one-trick lesson deals at random. `LessonDeals` draws four cards a seat and a leader until the trick teaches: the learner has to follow, has a choice, and pays with one card and not with another. All of that is found by playing the trick out with the lesson's own rules and strategy. Two in three have the queen of spades in them.

**What stays fixed.** `hearts.last_club` is still the trick of the tests and the scripted runs, which must know their cards. A host sets `LessonStage.trick` or `HostStory.trick` to tell a story about certain cards.

**Lines.** The authored lines of `hearts.last_club` name its cards. A random trick uses `trick_lines.dialogue`, whose lines have slots for the cards, and then the lines of the full hand.

**One set of tactics.** Any seat may hold any problem now, so the three share one ordered list in this lesson. They still differ in a full hand.

## ADR 012 • One resource for the look

**Decision (2026-12-23).** Everything a host would change to fit its own story is in one `TableSkin` resource, which every scene of the examples reads. Its defaults are the look of the examples. `CastNames` in the add-on holds what the characters are called, because the add-on writes sentences about them.

**Why not a Godot theme.** A theme covers labels and buttons. Cards, faces, the room and names are most of the look here.

**Cost.** The skin in use is global, and a table takes it when it is built. Two tables in different looks at the same time are not possible.
