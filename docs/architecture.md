# Architecture decisions

Created 2026-12-17 · Revised 2026-12-19 · Draft 0.3

These decisions supersede the December 17 dual-host and Rust-first proposals and the December 18 Card3D and Dialogic pairing. Integration feasibility remains unverified until the [spike](plan.md).

## ADR 001 • Godot only, typed GDScript first

Keep Hearts state, rules and strategies in scene-independent RefCounted classes. Use explicit types, stable card IDs and isolated per-session collections. Keep authored definitions separate from mutable runtime state. Run rules headlessly. Start with one concrete game and extract shared code as reuse appears.

**Rust escape hatch.** Keep expensive evaluators callable with plain inputs and results. Profile a representative exported build if a preview misses 2 ms or routine decisions exceed 50 ms repeatedly. These are investigation targets. Optimize the algorithm first. Only introduce a narrow optional GDExtension if a measured bottleneck remains and a benchmark demonstrates material improvement. Require result parity on fixtures and a functioning GDScript fallback. No Rust tooling or accelerator API in the POC.

## ADR 002 • One decision, two audiences

Choose visibility at setup. Each agent sees its hand and permitted history, never the other hands. Select the action and record its reason first. Face-up commentary may then reference visible cards to explain a consequence. It cannot change the decision. Concealed mode suppresses private reasons, highlights and reactions. Never expose undealt cards or pending passes. Freeze all pass selections before distributing incoming cards.

## ADR 003 • One state owner

The session owns turn order, cards, scoring and accepted actions. The table view displays zones and highlights and reports intent. The line presenter delivers authored lines and signals completion. Neither decides legality or advances a trick independently. See ADR 007 for the two ports.

For an NPC, select once, lock table input, highlight evidence, run the line, then commit the validated action once. For the learner, accept input only on their turn. Reject illegal input without mutation, restore any displaced visuals and explain the restriction. Animate accepted actions, settle the trick and trigger one result line. Re-enable input only when ready. Ignore duplicate callbacks by session and step ID. Restart invalidates outstanding callbacks and rebuilds the table.

Save only between hands. After each completed hand, give the host a snapshot with the resolved rules, schema, ruleset and implementation versions, scores, hand number, random state, visibility, taught concepts and consumed cue IDs. Keep the current hand's deal order so that leaving mid-hand restarts the same hand. Mid-hand save and resume is deferred.

## ADR 004 • Separate fact, assessment and dialogue

Rules report facts and violations. A strategy returns a card, a reason ID and supporting card IDs. The teaching layer checks visibility and selects an authored line. Narrative events follow committed results. Writers control tone. Missing lines fall back to factual feedback or silence. See [narrative events](narrative-events.md).

## ADR 005 • One interaction path

Build card descriptions from the permitted view and rule validation. For example, “Four of spades. Cannot play. Follow clubs.” Concealed opponents expose only a card back. Keyboard focus, click and drag use the same action validator. Keep focus distinct from teaching highlights.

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
- **Lines.** A small balloon scene that resolves a line key through Dialogue Manager 4 and shows speaker and text. Start from the add-on's example balloon. Highlights come from the session's step, never from tags in the dialogue file, so a line cannot reveal a card the visibility check withheld.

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
