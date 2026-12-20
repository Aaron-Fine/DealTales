# Hearts rules and explanations

Created 2026-12-18 · Design contract for the first teaching trick

The lesson needs one ruleset and three rules. A player should be able to tell why the four of spades is illegal, why James can discard the queen, and why a club wins a trick worth 13 points. All three answers come from the same code that settles play.

## What goes where

| Owner | Responsibility |
|---|---|
| `HeartsRuleset` resource | Name the convention and supply its point values. Ship one trusted project asset, `hearts_lesson.tres`. |
| `HeartsFixture` resource | Hold the starting position and a typed reference to the ruleset. No duplicated penalties, scripted moves or expected winners. |
| Session | Validate configuration once and copy its scalar values into a session-owned snapshot. Keep turn, hands and scores separate. |
| `HeartsRules` | Evaluate the actor’s candidates without mutation, validate commits and settle tricks in typed GDScript. |
| Presentation | Render permitted evidence as card descriptions, rule text and highlights. The line presenter voices the strategy selected by the NPC. |

Proposed POC shape, included here as a design example only.

```gdscript
class_name HeartsRuleset
extends Resource

@export var ruleset_id: StringName = &"hearts.lesson"
@export var revision: int = 1
@export var heart_points: int = 1
@export var queen_of_spades_points: int = 13
```

Reject a missing reference, unknown ID or revision, or negative point values before dealing. Do not silently substitute defaults for invalid data. The shipped fixture requires 1 and 13. Test-only copies may vary points to catch hard-coded UI values. Never mutate a cached resource during play. A restart creates fresh state. No preset selector, dynamic discovery or persistent save format in v0.1.

## Type boundary

Use concrete types for parameters, returns, fields, local variables, collection elements and project-owned signal payloads. Prefer named classes and named enums over string flags. The following names describe the contract. Keep small records together where convenient.

| Type | Fields or behavior |
|---|---|
| `Card` | Stable card identity with named `Suit` and `Rank` enums. Treat card definitions as read-only. |
| `RuleResult` | `card: Card`, `allowed: bool`, `rule: RuleId`, `reason: RuleReason`, `relevant_cards: Array[Card]`. Use a typed empty array when no highlight applies. |
| `TrickResult` | `winner: Seat`, `winning_card: Card`, `penalty_cards: Array[Card]`, `points: int`. Attach separate typed rule IDs and reasons for winner and penalty facts. |
| `PlayDecision` | Selected legal card, `StrategyReason` and permitted supporting cards. Strategy reasons never grant permission. |

Use named enums for `Seat`, `RuleId`, `RuleReason` and `StrategyReason`. Give persisted enum members explicit numeric values. Map each rule to one stable external key below. Keep string keys at resource, translation and plug-in boundaries. Convert dynamic input once, check type, membership and ownership, and reject invalid or stale input without mutation. No untyped dictionaries or Variant payloads between domain functions. Treat type warnings in project code as failures. Isolate any unavoidable plug-in exceptions in adapters.

## Evaluate a trick

1. Start with the acting seat’s hand. With no lead in this mid-hand, hearts-broken fixture, all held cards are candidates. Otherwise collect cards matching the led suit once.
2. Produce one typed result per held card. If matches exist, permit only those cards. If none exist, keep every candidate and record the void. Never let an independent veto empty a legal hand.
3. The bot filters allowed results. The table uses the same results for keyboard focus, pointer input, restrictions and highlights. Before commit, check the turn and card against the current position using the same evaluator. A preview cannot change the hand, turn, score or random state.
4. After four accepted plays, compare ranks only within the led suit. Sum penalties from the snapshot for all four cards. Publish one result and one applicable narrative cue. Explanations use the returned winner, point value and evidence.

| Situation | Rule reason | Learner-facing result |
|---|---|---|
| Learner tries 4♠ | `MUST_FOLLOW` | “Clubs were led. Play one of your clubs.” Mark 5♣ and K♣. |
| Learner selects 5♣ | `FOLLOWS_SUIT` | “The five follows clubs.” |
| James can discard Q♠ | `VOID_IN_LED_SUIT` | “James has no clubs.” His preference for shedding the queen belongs to strategy. |
| Learner plays K♣ and James discards Q♠ | `HIGHEST_LED` and `PENALTY_TOTAL` | “Your king was the highest club. The queen adds 13 points.” |

Use a separate `OPEN_LEAD` reason when there is no led card. Only the actor or authorized face-up audience sees private evidence before play. In a concealed deal, the public explanation of a void waits until an off-suit play establishes it.

## Traceability

Reference H1 is [Pagat Hearts, Play and Scoring](https://www.pagat.com/reverse/hearts.html), consulted 2026-12-18. The [verification checks](verification.md) use the following stable keys. The fixture assumes an ordinary mid-hand trick. Moon scoring is outside this exercise.

| Rule ID | Convention | Reference | Check |
|---|---|---|---|
| `hearts.follow_suit` | Follow the led suit when possible | H1, Play | R01 |
| `hearts.trick_winner` | Highest rank in the led suit wins | H1, Play | R02 |
| `hearts.penalties` | One per heart and thirteen for Q♠ | H1, Scoring | R03 |
| `hearts.objective` | Penalty points count against the player who takes them and the lowest score wins | H1, Scoring | P07 and the [POC checks](verification.md#poc-checks) |

`hearts.objective` is a concept ID and has no `RuleId` or `RuleReason`. Those types describe whether a card may be played and how a trick settles, and the objective decides neither. The fixture lists the concept, the session states it once through the line key `intro_objective` with the two point values as typed arguments, and `HeartsRuleText` supplies the factual wording.

## Growth by milestone

- **v0.2 playable match** — Extend the same typed resource to one complete four-player convention. Add named policies where choices interact, including opening restrictions, breaking hearts, moon awards and ties. Validate combinations. Apply opening restrictions to the remaining candidates after following suit, preserving forced exceptions. Document chosen values, sources and tests before implementing each policy.
- **v0.3 teaching MVP** — Generate the active rules summary from the resolved values and rule IDs with original descriptions and examples. Persist those values, ruleset ID, revision and compatible implementation version. Restore that snapshot even if the asset changes. Migrate explicitly or reject incompatible saves with an explanation.
- **Later** — Add named variants, household presets and differences from the familiar ruleset when a second convention warrants them. Consider a detailed restriction trace for debugging. No general rule interpreter, per-card scripting or user-loaded executable resources are planned.

[Godot Card Game Framework](https://github.com/db0/godot-card-game-framework) inspired the separation of definitions from execution and preflight checks. DealTales uses its own typed Hearts functions. No framework code or runtime dependency is introduced.
