# Architecture decisions

Created 2026-12-17 · Draft 0.1

## ADR 001 • One Rust rules implementation

Proposed. Each game owns typed state, legal actions, phases, scoring and validation. Start with modules in a single core crate. Add independent binding crates only as needed. Extract shared mechanics after demonstrated reuse. The cost is tolerating some duplication while learning where the games differ.

Expose start, observe, preview, apply, assess and restore operations. An accepted action returns a new snapshot and ordered facts. An invalid action returns a structured reason and preserves the original snapshot. A partial UI selection is a preview. Commit a Cassino capture with all its groups atomically.

## ADR 002 • Restrict information by construction

Proposed. The rules module owns the deal. Ordinary agents receive a player view, their own memory and an independent random stream. Never pass the full deal, future shuffle seed, omniscient evaluation or other players’ intentions. Derive ordinary recommendations before running exposed-hand comparisons. A face-up hand exposes current hands only. Future draws, starter and undealt stock stay hidden.

For simultaneous Hearts passing, collect commitments against frozen observations. Reveal incoming cards only after all commitments. Filter facts, reasons and highlights for each audience before host delivery. Treat save files as trusted local data. This design does not prevent a user inspecting their own saves.

## ADR 003 • Persist values

Proposed. Keep format, ruleset, agent and random algorithm versions with the snapshot. Record physical card locations, phase, pending actions, scores, memories and random states. Save accepted actions for historical replay, avoiding dependence on reproducing future bot versions. Migrate known formats explicitly and reject unsupported versions clearly.

Test immutable snapshot reassignment through a narrow C ABI for Ren’Py and godot-rust GDExtension for Godot. Verify native loading on packaged builds first. Specify buffer ownership, error codes and panic containment before publishing bindings. Keep Python research tools and .NET bots outside the shipping dependency graph.

## ADR 004 • Separate fact, assessment and dialogue

Proposed. Rules emit committed facts. Assessors compare options using a named objective and frozen view. The story layer owns voice, pacing and lasting relationship changes. A failed assessment suppresses strategy praise while factual events remain usable. See [narrative events](narrative-events.md).
