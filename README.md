# DealTales

Created 2026-12-17 · Draft 0.1

A proposed Rust library for Ren’Py and Godot. The first playable milestone is a four-seat Hearts teaching hand. A learner can ask an opponent what they plan to do, see how the exposed hands change that advice, and try a different play without losing the original deal.

## Project status

Design stage. The engine and host bindings have yet to be implemented.

## Three pillars

- **Gameplay** — Play Hearts, Cassino, Cribbage and Gin Rummy under documented rules with reproducible deals.
- **Teaching** — Characters explain how they would play with ordinary knowledge, then revisit the decision with hands exposed. A beginner and an expert can disagree.
- **Narrative** — Give writers separate cues for a strong decision, a lucky break and a reversal. A character can recognize a lesson that the player later puts to use.

## Reading guide

- [Scope and acceptance](docs/requirements.md) defines what a player should experience.
- [Architecture decisions](docs/architecture.md) outlines ownership of rules, knowledge and save data.
- [Teaching profiles](docs/teaching.md) maps capabilities to the four games.
- [Narrative events](docs/narrative-events.md) defines cues a writer can use safely.
- [Verification and risks](docs/verification.md) lists experiments in implementation order.
- [Sources and reuse](docs/provenance.md) records references, naming options and release checks.

## First scene

The instructor leads a practice deal. On the learner’s first meaningful choice, pause for a prediction. Show two legal plays and what each protects. Let the learner choose. Resolve the trick, then ask which conclusions depended on seeing everyone’s cards. Repeat the same position with hands hidden. The learner should be able to give a reason that still holds.

Success means the learner can transfer that reasoning to a fresh deal. A win on the practice hand is weak evidence of learning.

## License

DealTales is licensed under the [Mozilla Public License 2.0](LICENSE). See [contribution and licensing notes](CONTRIBUTING.md).
