# Scope and acceptance

Created 2026-12-17 · Revised 2026-12-18 · Draft 0.2

## Teaching trick • v0.1.0

Use the [fixed position](teaching.md). P01–P09 and R01–R04 are required. P10 is a stretch check.

| ID | Pass condition |
|---|---|
| P01 | Card3D shows all four hands from the start, each with four readable cards. |
| P02 | William, Emily and James make deterministic legal choices from their own observations. The first matching rule supplies the card and reason ID. |
| P03 | Each NPC explains their own action through authored Dialogic lines matching the recorded reason. |
| P04 | Referenced visible cards are highlighted during the line and cleared afterward. Wait for the learner to advance before moving the card. |
| P05 | Both clubs are playable. Selecting either off-suit card explains the restriction and changes no game state. |
| P06 | The learner can choose either club by keyboard or pointer. Focus exposes a readable card name, playability and any restriction without relying on color. |
| P07 | Show why the highest club wins, who took Q♠ and why the trick costs 13. |
| P08 | The recipient determines the reaction. Skipping or double-clicking cannot duplicate a move or reaction. |
| P09 | Scene and tests load the same scenario resource. Restart restores the same position and permits the other choice. Demonstrate both paths in a standalone desktop export with unmodified plug-ins and run core tests headlessly. |
| P10 | Start a separate concealed run with identical choices and no opponent-hand leaks. |

### Required POC rules checks

See the [typed contract](rules.md) and [test procedures](verification.md).

| ID | Pass condition |
|---|---|
| R01 | One typed evaluation supplies legal and rejected cards, stable reasons and authorized highlights, including a legal discard when void. |
| R02 | The highest led-suit card wins. Resolution identifies the card and seat independently of penalty value. |
| R03 | The same validated snapshot drives numeric penalties and displayed scoring feedback. |
| R04 | The scene and tests use one typed resource through the fixture. Invalid settings fail before play. Domain types remain explicit and session data stays isolated. |

## Hearts MVP • v0.3.0

| ID | Pass condition |
|---|---|
| G01 | Complete a documented four-player Hearts match with three bots. Reject illegal actions without state changes. |
| G03 | Display the effective rules with examples. Saved sessions retain the exact resolved values and versions or report incompatibility explicitly. |
| T01 | Three profiles demonstrate different tactics on fixtures and explain their own choices accurately. |
| T02 | Changing visibility at setup changes authorized presentation only. Swapping undisclosed cards leaves the acting player's ordinary decision unchanged. |
| T03 | Explain legal restrictions at the decision, highlight playable cards, and provide an illustrated or worked example for each core rule. Never invent a choice on a forced play. |
| N01 | Score and outcome cues remain distinct from skill judgments. Lucky and forced plays earn no automatic strategy praise. |
| N02 | No private information escapes through speech, highlights, history or delayed cues. |
| S01 | Reload at a stable decision and reproduce subsequent actions, scores and cue IDs without repeated rewards. |
| S02 | Review the previous trick’s plays, winner and penalties without advancing the session or exposing private hands. |
| H01 | Godot desktop export and headless rules agree on the same deal and actions. |
| H02 | The learner can silence commentary without changing legality, scores or access to rules. |

Former multi-deck test G02 and hypothetical branch T04 are deferred. The [plan](plan.md) defines the intermediate playable milestone.
