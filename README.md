# DealTales

Created 2026-12-17 · Revised 2026-12-19 · Draft 0.3

DealTales is a proposed Godot add-on for learning traditional card games through play, built to run as a mini-game inside a host story. In a face-up Hearts lesson, opponents explain their own choices, the table shows which rules apply, and the characters react to the result.

## Project status

Building v0.1. Start with the [delivery plan](docs/plan.md). A throwaway spike came first, to find out whether one taught trick is worth playing. The rules, strategies and lesson session are typed GDScript under `addons/dealtales/` and run headlessly against fake ports. The first table uses Simple Cards v2 and the first lines use Dialogue Manager 4, both behind ports so the add-on depends on neither. Run `just setup`, then `just verify`. See the [development guide](docs/tooling.md). No packaged build yet.

## Three pillars

- **Gameplay** — Start with Hearts, then explore Cassino, Cribbage and Gin Rummy under documented rules with reproducible deals.
- **Teaching** — A casual player saves a low card. An experienced player plans for the next trick. Each speaks from their own perspective while the learner sees the whole table.
- **Narrative** — Give writers separate cues for a strong decision, a lucky break and a reversal. A character can recognize a lesson that the player later puts to use.

## Reading guide

- [Scope and acceptance](docs/requirements.md) defines what a player should experience.
- [Architecture decisions](docs/architecture.md) outlines ownership of rules, knowledge and save data, and the two ports a host plugs into.
- [Hearts rules](docs/rules.md) connects typed settings to legality, scoring and explanations.
- [Teaching profiles](docs/teaching.md) maps capabilities to the four games.
- [Narrative events](docs/narrative-events.md) defines cues a writer can use safely.
- [Development environment](docs/tooling.md) describes the planned CLI, CI and optional tools. See [AGENTS.md](AGENTS.md) for coding agent guidance.
- [Verification and risks](docs/verification.md) lists experiments in implementation order.
- [Sources and reuse](docs/provenance.md) records references, dependencies and release checks.

## First scene

William leads a club. Emily has two ways to duck the trick. She plays the higher club and explains why she keeps the three. You have two clubs too. Can you tell who will take the queen of spades before James acts? [Play through the fixture on paper](docs/teaching.md).

Success means the learner can transfer that reasoning to a fresh deal. A win on the practice hand is weak evidence of learning.

## License

DealTales is licensed under the [Mozilla Public License 2.0](LICENSE). See [contribution and licensing notes](CONTRIBUTING.md).
