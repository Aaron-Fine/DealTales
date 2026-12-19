# Architecture decisions

Created 2026-12-17 · Revised 2026-12-18 · Draft 0.2

These decisions supersede the December 17 dual-host and Rust-first proposals. Integration feasibility remains unverified.

## ADR 001 • Godot only, typed GDScript first

Keep Hearts state, rules and strategies in scene-independent RefCounted classes. Use explicit types, stable card IDs and isolated per-session collections. Keep authored definitions separate from mutable runtime state. Run rules headlessly. Start with one concrete game and extract shared code as reuse appears.

**Rust escape hatch.** Keep expensive evaluators callable with plain inputs and results. Profile a representative exported build if a preview misses 2 ms or routine decisions exceed 50 ms repeatedly. These are investigation targets. Optimize the algorithm first. Only introduce a narrow optional GDExtension if a measured bottleneck remains and a benchmark demonstrates material improvement. Require result parity on fixtures and a functioning GDScript fallback. No Rust tooling or accelerator API in the POC.

## ADR 002 • One decision, two audiences

Choose visibility at setup. Each agent sees its hand and permitted history, never the other hands. Select the action and record its reason first. Face-up commentary may then reference visible cards to explain a consequence. It cannot change the decision. Concealed mode suppresses private reasons, highlights and reactions. Never expose undealt cards or pending passes. Freeze all pass selections before distributing incoming cards.

## ADR 003 • One state owner

The session owns turn order, cards, scoring and accepted actions. Card3D displays zones and highlights and reports intent. Dialogic delivers authored lines and signals completion. Neither plug-in decides legality or advances a trick independently.

For an NPC, select once, lock table input, highlight evidence, run the line, then commit the validated action once. For the learner, accept input only on their turn. Reject illegal input without mutation, restore any displaced visuals and explain the restriction. Animate accepted actions, settle the trick and trigger one result line. Re-enable input only when ready. Ignore duplicate callbacks by session and step ID. Restart invalidates outstanding callbacks and rebuilds the table.

At MVP save boundaries persist the resolved rules snapshot, schema, ruleset and implementation versions, deal order, phase, scores, action history, agent memory, random state, visibility, taught concepts and consumed cue IDs. Restore independent values and rebuild visuals at a stable decision. Skip mid-animation saves.

## ADR 004 • Separate fact, assessment and dialogue

Rules report facts and violations. A strategy returns a card, a reason ID and supporting card IDs. The teaching layer checks visibility and selects an authored line. Narrative events follow committed results. Writers control tone. Missing lines fall back to factual feedback or silence. See [narrative events](narrative-events.md).

## ADR 005 • One interaction path

Build card descriptions from the permitted view and rule validation. For example, “Four of spades. Cannot play. Follow clubs.” Concealed opponents expose only a card back. Keyboard focus, click and drag use the same action validator. Keep focus distinct from teaching highlights.

A lesson step displays the relevant cards and line together. Wait for explicit advance, consume the input once, then release the highlights and animate. Do not let the same press select a card. The optional concealed run omits private steps. The MVP can reuse the accepted action log for a read-only last-trick view.

## ADR 006 • Typed rules, shared evaluation

Adopt the [Hearts rules contract](rules.md) starting in the POC. Store selected conventions in a typed Godot Resource and execute them in typed GDScript. Every enforced rule has a stable ID linked to its source and checks. The session validates and snapshots the effective rules. One side-effect-free evaluation explains permitted and rejected moves to the AI and presentation. Only commit mutates play. The MVP displays the active convention and saves its resolved values.

Keep the types concrete through domain code and project signals. Validate dynamic data at the edges. Avoid a generic rules language, global mutable settings and duplicate legality checks in Card3D or Dialogic.
