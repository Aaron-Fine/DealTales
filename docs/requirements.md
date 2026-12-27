# Scope and acceptance

Created 2026-12-17 · Revised 2026-12-21 · Draft 0.4

The [v0.0 spike](plan.md) has no acceptance checks. It ends with four written answers.

## Teaching trick • v0.1.0

Use the [fixed position](teaching.md). P01–P09, R01–R04, I01 and F01 are required.

| ID | Pass condition |
|---|---|
| P01 | The table shows all four hands from the start, each with four readable cards. |
| P02 | William, Emily and James make deterministic legal choices from their own observations. The first matching rule supplies the card and reason ID. |
| P03 | Each NPC explains their own action through an authored line matching the recorded reason. |
| P04 | Referenced visible cards are highlighted during the line and cleared afterward. Wait for the learner to advance before moving the card. |
| P05 | Both clubs are playable. Selecting either off-suit card explains the restriction and changes no game state. |
| P06 | The learner can choose either club by keyboard or pointer. Focus exposes a readable card name, playability and any restriction without relying on color. |
| P07 | State the objective before the first play: points are bad and the lowest score wins, with the cost of a heart and of Q♠ taken from the rules in play. Keep it in view while the learner decides. Show why the highest club wins, who took Q♠, why the trick costs 13 and that points count against whoever takes them. |
| P08 | The recipient determines the reaction. Skipping or double-clicking cannot duplicate a move or reaction. |
| P09 | Scene and tests load the same scenario resource. Restart restores the same position and permits the other choice. Core tests run headlessly against fake ports. Both routes play in a desktop export launched by hand, with unmodified plug-ins. |

### Host and learner checks

| ID | Pass condition |
|---|---|
| I01 | A host scene outside `addons/dealtales/` starts the lesson, receives one typed result with the queen's recipient, score deltas and cue IDs, and continues its own story on a branch chosen from that result. The add-on references no card or dialogue plug-in. Swapping either adapter for a fake changes no session code. |
| F01 | One person new to Hearts plays the export unaided. Record whether they can explain why the king took points and why James could discard, and whether they asked to continue. A no on the second question is a recorded failure that blocks v0.2 until the lesson changes. |

### Required rules checks

See the [typed contract](rules.md) and [test procedures](verification.md).

| ID | Pass condition |
|---|---|
| R01 | One typed evaluation supplies legal and rejected cards, stable reasons and authorized highlights, including a legal discard when void. |
| R02 | The highest led-suit card wins. Resolution identifies the card and seat independently of penalty value. |
| R03 | The same validated snapshot drives numeric penalties and displayed scoring feedback. |
| R04 | The scene and tests use one typed resource through the fixture. Invalid settings fail before play. Domain types remain explicit and session data stays isolated. |

## Playable hand • v0.2.0

| ID | Pass condition |
|---|---|
| P10 | A concealed run with identical choices leaks no opponent-hand detail through cards, lines, highlights or focus text. Hidden cards are card backs, never real cards turned over. |
| H03 | The host sets the length before dealing. One hand, a fixed count and play-to-score all end with one typed result. |

V02, V04 and V05 from [verification](verification.md#toolchain-checks) become required here.

## Hearts MVP • v0.3.0

| ID | Pass condition |
|---|---|
| G01 | Complete a documented four-player Hearts hand with three bots, and a multi-hand session when the host asks for one. Reject illegal actions without state changes. |
| G03 | Display the effective rules with examples. A hand-boundary snapshot retains the exact resolved values and versions or reports incompatibility explicitly. |
| T01 | Three profiles demonstrate different tactics on fixtures and explain their own choices accurately. |
| T02 | Changing visibility at setup changes authorized presentation only. Swapping undisclosed cards leaves the acting player's ordinary decision unchanged. |
| T03 | Explain legal restrictions at the decision, highlight playable cards, and provide an illustrated or worked example for each core rule. Never invent a choice on a forced play. |
| N01 | Score and outcome cues remain distinct from skill judgments. Lucky and forced plays earn no automatic strategy praise. Praise is requested only for a `standout_play` cue, which the [standout judge](narrative-events.md#the-standout-judge--v03) raises from the acting seat's own view before the play, with two legal cards and a certain difference. It reads no result and no other hand. |
| N02 | No private information escapes through speech, highlights, history or delayed cues. |
| S02 | Review the previous trick’s plays, winner and penalties without advancing the session or exposing private hands. |
| S03 | After each completed hand the host receives a snapshot of scores, hand number, seed state, taught concepts and consumed cue IDs. Resuming from it replays no reward. Leaving mid-hand restarts that hand from the same deal. |
| H01 | Godot desktop export and headless rules agree on the same deal and actions. |
| H02 | The learner can silence commentary without changing legality, scores or access to rules. |
| I02 | The host example runs a hand between two story beats, reads the result and resumes. Starting a second lesson later in the same host session carries no state from the first beyond the snapshot the host passes in. |
| F02 | A learner plays a fresh deal unaided. Record whether they explain one legal restriction, apply one tactic, and choose to play another hand. |

**Status 2026-12-21.** Every row but F02 has an automated check, in the headless suites, the scene suites or the scripted runs of the editor build and the export. See [verification](verification.md#the-talking-table--v03). F02 is open: no learner has been watched.

## Four games • v0.4.0

| ID | Pass condition |
|---|---|
| G04 | A whole match of Cassino, Cribbage and Gin Rummy can be played against each character under every option. Generated matches keep 52 cards and accept no illegal move. |
| G05 | A played table and a bare session agree on scores and turns for the same seed and moves. |
| G06 | Every way into a game starts with the other hands face down: the menus, `just play-hand`, the whole-hand host story and a setup nobody touched. Face up is a choice. The one-trick lesson is the exception, since it teaches by showing every hand. |
| T05 | Advice rests only on what the learner may know, changes nothing, and earns no praise when followed. This holds in all four games. |
| T06 | Every rule of the three games has a page, and every page with an example works it out by the game's own code. |
| T07 | Each character of the three games plays by layered techniques. Taking one away changes its play, a reason names a technique that decided, and a host can add its own. |
| T08 | The one-trick lesson deals another trick every time. In each the learner must follow suit and the choice decides who pays. Every line fits the cards. |
| T09 | The discard practice asks about real turns that differ on every visit, shows nothing the learner's side did not see, and gives a true reason for every card that can be chosen. A missed idea comes back. |
| I04 | One resource changes the cards, the characters with their names, and the room. No usual name is left on a table in another skin. |
| I05 | A host story plays a two-player match a deal at a time. It keeps the match as plain data, frees the table between deals and picks its words from the scores and cues. The interrupted match ends as the uninterrupted one does. Damaged data starts a new match and says so. |
| S06 | One page of settings holds for all four games and opens from the first screen, a lobby and every table. Each helper can be switched off alone or by one of three levels, in the middle of a hand too. The scores, whose turn it is and what may be done now always show. |
| S04 | The front door keeps results, options, lessons given and a match in play between visits. A damaged file loses only what cannot be read. |
| S05 | A scored Hearts hand can be looked through trick by trick. During play only the last trick can. |
| I03 | Esc goes back one step at a time. At a table it pauses, and only a second choice leaves for the lobby. A finished match is left at once. |
| I06 | The pause stops the game, says what becomes of the match and leads to the settings and the rules and back. Dealing again asks first once the learner has passed or played. |

**Status 2026-12-23.** Every row has an automated check. No person has reviewed the tables or learned a game from them.

Mid-hand save and resume of Hearts, former S01, is deferred along with multi-deck test G02 and hypothetical branch T04. The [plan](plan.md) defines the intermediate milestones.
