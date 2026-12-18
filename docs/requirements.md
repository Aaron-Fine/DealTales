# Scope and acceptance

Created 2026-12-17 · Draft 0.1

The initial target is local, single-player narrative play with computer opponents. Desktop is the first packaging experiment. Online services, real-money play, a rules scripting language, neural training and mobile releases are outside this first milestone.

| ID | Requirement | Observable acceptance test |
|---|---|---|
| G01 | Enforce one documented ruleset for each supported game. | Replay a legal fixture and reject an illegal action without changing state. |
| G02 | Preserve physical card identity independently of rank and suit. | Two identical faces from different packs can move independently in a core test. |
| T01 | Each teacher states an opening plan, ordinary choice and reason. | Two profiles can disagree on a fixed hand and cite different evidence. |
| T02 | Separate ordinary advice from face-up commentary. | Swap unseen hands. Only eligible commentary changes. |
| T03 | Explain a legal alternative and its downside when available. | A forced move receives a rule explanation without fabricated alternatives. |
| T04 | Preserve the original game when exploring a branch. | Closing a preview leaves state, random streams and next NPC action unchanged. |
| N01 | Distinguish decision quality, score swings and outcomes. | A losing decision can earn praise. A lucky win can receive celebration alone. |
| N02 | Respect what each speaker knows. | A private cue never reaches an uninformed character, including after reload. |
| S01 | Resume at a decision boundary. | Save, load and replay yield the same next action and event IDs under the same versions. |
| H01 | Share one Rust implementation between hosts. | Both packaged hosts reproduce a headless transcript. |
| H02 | Allow hints, exposed hands, review and branching to be configured separately. | Disabling hints leaves legal actions and scores unchanged. |

## Decisions still open

Select initial operating systems and the first host for the complete scene. Specify passing cycle and moon scoring in Hearts, build obligations and sweeps in Cassino, counting and muggins in Cribbage, and knock limits and bonuses in Gin before accepting corresponding fixtures.
