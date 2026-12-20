# Hearts rules and explanations

Created 2026-12-18 · Revised 2026-12-20 · Design contract for the teaching trick and the v0.2 playable hand

The lesson needs one ruleset and three rules. A player should be able to tell why the four of spades is illegal, why James can discard the queen, and why a club wins a trick worth 13 points. All three answers come from the same code that settles play.

## What goes where

| Owner | Responsibility |
|---|---|
| `HeartsRuleset` resource | Name the convention and supply its point values and policies. Two trusted project assets ship: `hearts_lesson.tres` for the one-trick lesson and, from v0.2, `hearts_standard.tres` for a [complete hand](#the-complete-convention--v02). |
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
| `PlayingCard` | Stable card identity with named `Suit` and `Rank` enums. Treat card definitions as read-only. |
| `RuleResult` | `card: PlayingCard`, `allowed: bool`, `rule: RuleId`, `reason: RuleReason`, `relevant_cards: Array[PlayingCard]`. Use a typed empty array when no highlight applies. |
| `TrickResult` | `winner: Seat`, `winning_card: PlayingCard`, `penalty_cards: Array[PlayingCard]`, `points: int`. Attach separate typed rule IDs and reasons for winner and penalty facts. |
| `PlayDecision` | Selected legal card, `StrategyReason` and permitted supporting cards. Strategy reasons never grant permission. |

The domain card type is `PlayingCard`, because Simple Cards owns the global name `Card`. Use named enums for `Seat`, `RuleId`, `RuleReason` and `StrategyReason`. Give persisted enum members explicit numeric values. Map each rule to one stable external key below. Keep string keys at resource, translation and plug-in boundaries. Convert dynamic input once, check type, membership and ownership, and reject invalid or stale input without mutation. No untyped dictionaries or Variant payloads between domain functions. Treat type warnings in project code as failures. Isolate any unavoidable plug-in exceptions in adapters.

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

## The complete convention • v0.2

Settled 2026-12-20, before any full-hand code. Reference H1 is [Pagat Hearts](https://www.pagat.com/reverse/hearts.html), read again on 2026-12-20. “Main” means H1 describes the rule in its main text. “Variation” means H1 lists it under Variations as something some players do. The wording below is ours. Each row names the [convention check](verification.md#convention-checks) that covers it.

The shipped asset is `hearts_standard.tres`, ruleset ID `hearts.standard`, revision 1. `hearts_lesson.tres` stays as the one-trick lesson ruleset. It names point values only, so it can settle a mid-hand trick and nothing else. A full hand needs the complete convention and setup refuses anything less.

| Rule ID | Policy on the ruleset | What we play | H1 | Check |
|---|---|---|---|---|
| `hearts.deal` | Fixed | Four players and all 52 cards. Each seat gets 13. The order comes from a seed, so the same seed gives the same hands. | Main, Deal and Passing | K01 |
| `hearts.passing` | `pass_cycle = LEFT_RIGHT_ACROSS_HOLD`, `pass_count = 3` | Before play each seat chooses three cards for another seat. Hand 1 passes to the left, hand 2 to the right, hand 3 across, and on hand 4 nobody passes. Hand 5 starts the cycle again. Left is the next seat clockwise. Every seat's choice is fixed before any seat receives a card. | Main, Deal and Passing. H1 lists other cycles as variations. | K02 |
| `hearts.opening_lead` | `opening_lead = TWO_OF_CLUBS` | The seat holding 2♣ after the pass leads it to the first trick. No other card may open the hand. | Main, Play of the Hand. The older rule, lead from the dealer's left, is a variation. | K03 |
| `hearts.first_trick` | `first_trick = NO_PENALTY_CARDS` | Nobody may play a heart or Q♠ on the first trick. A seat with no club and nothing but hearts and Q♠ may play any of them. The check runs on the cards left after following suit, so it can never leave a seat without a legal card. | **Variation**, Play of the Hand: “some play” that points are illegal on the first trick. H1's main text has no such restriction. The other value, `ANY_CARD`, is the main text. | K04 |
| `hearts.breaking_hearts` | `hearts_breaking = HEART_PLAYED` | A heart may not be led until a heart has been played to an earlier trick. A leader holding only hearts may lead one. Q♠ does not break hearts. A leader holding only hearts and Q♠ must lead Q♠. | Main, Play of the Hand. The other value, `HEART_OR_QUEEN_PLAYED`, is the variation in which Q♠ also breaks hearts. Letting a hearts-and-queen leader choose a heart is a variation we do not play. | K05 |
| `hearts.follow_suit` | Fixed | Follow the led suit when possible. A seat with no card of it may play any card, subject to the first-trick policy. | Main, Play of the Hand | K06, R01 |
| `hearts.trick_winner` | Fixed | The highest card of the led suit wins and its seat leads next. | Main, Play of the Hand | K06, R02 |
| `hearts.penalties` | `heart_points = 1`, `queen_of_spades_points = 13` | A seat scores the penalty cards in the tricks it took. A hand holds 26 points before any adjustment. | Main, Scoring | K07, R03 |
| `hearts.shooting_the_moon` | `moon = ADD_TO_OTHERS` | A seat that takes all thirteen hearts and Q♠ scores nothing for the hand and every other seat scores the hand's full total, 26. The test is the fourteen cards, never a point count. | **Variation**, Scoring. H1's main text lets the shooter choose between this and taking 26 off their own score. “All the other players always have 26 points added” is one of the listed fixed forms. It matches the [worked fixture](narrative-events.md#worked-hearts-fixture). | K08 |
| `hearts.match_end` | `MatchLength` chosen by the host | The host picks the length before the deal: one hand, a fixed number of hands, or play until a seat has reached or passed a target at the end of a hand. The target defaults to nothing. A host that wants the usual game names 100. The lowest total wins. | Target play to 100 is Main, Object of the Game and Scoring. One hand and a fixed count are DealTales session lengths with no H1 counterpart. | K09 |
| `hearts.ties` | `ties = SHARED` | Seats level on the lowest total share the result. The result lists every such seat and carries a separate tie fact. No extra hand is dealt. | H1's main text is silent. Extra hands until one seat leads is a variation we do not play. | K10 |

Named policies are enums on the ruleset with explicit numbers. Each enum's zero is `UNSET`, so a field left out of an asset fails validation and never falls back to a default. Setup rejects, before any card is dealt:

- a ruleset whose ID or revision is unknown, or whose points are negative, as in v0.1
- `hearts.standard` with any policy unset or outside its enum, or a pass count other than three
- `hearts.lesson` with any policy set, because that ruleset describes one trick
- a seeded or dealt hand under `hearts.lesson`
- a length with a hand count below one or a target below one
- play to a target when a heart and Q♠ both cost nothing, since no total could ever reach it (K11)

### Order of evaluation

One evaluation still answers every question about a card. It runs in this order and each step works on the candidates the step before left.

1. No card led and this is the hand's first trick: if the seat holds 2♣, only 2♣ is a candidate. Other cards are refused with `MUST_LEAD_TWO_OF_CLUBS` and 2♣ as evidence.
2. A card is led: the candidates are the seat's cards of that suit. Others are refused with `MUST_FOLLOW`. With none, every card is a candidate and the seat is void.
3. First trick, void: under `NO_PENALTY_CARDS`, hearts and Q♠ are refused with `NO_PENALTY_ON_FIRST_TRICK` while another candidate exists. When none exists every card is allowed with `ONLY_PENALTY_CARDS`.
4. No card led, later trick, hearts not broken: hearts are refused with `HEARTS_NOT_BROKEN` while another candidate exists. When none exists every heart is allowed with `ONLY_HEARTS_TO_LEAD`.

A refusal names the cards that may be played instead as its evidence, taken from the acting seat's own hand. Steps 3 and 4 never remove the last candidate, so the legal set is never empty (K06).

### New rule and reason numbers

`RuleId`: `OPENING_LEAD = 5`, `FIRST_TRICK = 6`, `BREAKING_HEARTS = 7`, `PASSING = 8`, `SHOOTING_THE_MOON = 9`, `MATCH_END = 10`, `DEAL = 11`, `TIES = 12`.

`RuleReason`: `MUST_LEAD_TWO_OF_CLUBS = 9`, `LEADS_TWO_OF_CLUBS = 10`, `NO_PENALTY_ON_FIRST_TRICK = 11`, `ONLY_PENALTY_CARDS = 12`, `HEARTS_NOT_BROKEN = 13`, `ONLY_HEARTS_TO_LEAD = 14`, `PASS_ACCEPTED = 15`, `PASS_WRONG_COUNT = 16`, `PASS_REPEATS_CARD = 17`, `PASS_NOT_OPEN = 18`.

## Growth by milestone

- **v0.2 playable match** — Extend the same typed resource to one complete four-player convention. Add named policies where choices interact, including opening restrictions, breaking hearts, moon awards and ties. Validate combinations. Apply opening restrictions to the remaining candidates after following suit, preserving forced exceptions. Document chosen values, sources and tests before implementing each policy.
- **v0.3 teaching MVP** — Generate the active rules summary from the resolved values and rule IDs with original descriptions and examples. Persist those values, ruleset ID, revision and compatible implementation version. Restore that snapshot even if the asset changes. Migrate explicitly or reject incompatible saves with an explanation.
- **Later** — Add named variants, household presets and differences from the familiar ruleset when a second convention warrants them. Consider a detailed restriction trace for debugging. No general rule interpreter, per-card scripting or user-loaded executable resources are planned.

[Godot Card Game Framework](https://github.com/db0/godot-card-game-framework) inspired the separation of definitions from execution and preflight checks. DealTales uses its own typed Hearts functions. No framework code or runtime dependency is introduced.
