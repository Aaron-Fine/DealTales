# Cassino, Cribbage and Gin Rummy

Added 2026-12-23 · v0.4

Three games for two under one session. The learner plays against William, Emily or James. This page holds the conventions, where each comes from, and how the code is laid out. The rules page in the game says the same with worked examples, from `DuelRulesReference`.

## Conventions

**How far these are checked.** Every row was held against Pagat's pages on 2026-12-23: [Casino](https://www.pagat.com/fishing/casino.html), [Gin Rummy](https://www.pagat.com/rummy/ginrummy.html) and [Six Card Cribbage](https://www.pagat.com/adders/crib6.html). “Main” means the page describes the rule in its main text. “Variation” means it lists it as something some players do. “Ours” means it is a choice of this project. The wording below and in the game is ours.

The first value of an option is the default. Options are `DuelOption` records, so a chooser is built from them.

### Cassino

| Rule | As played | Pagat |
|---|---|---|
| Deal | Four cards each and four face up. Four more each when both hands are empty, none to the table. The table says when the last are dealt. The deal changes sides. | Main |
| Points | Most cards 3, most spades 1, 10♦ 2, 2♠ 1, each ace 1. A level count of cards or spades scores for nobody. | Main |
| Taking | One card takes cards of its rank and groups that add up to it, as many as there are. Each card serves in one group. A card may be left though it could take. | Main |
| `pictures` | A picture card takes one card of its rank, or every match. | One: Main. Every match: Ours |
| Building | A build is made with a card from the hand, for a number the builder holds, and is taken whole by a card of that number. | Main |
| Changing a build | A build of one group may be raised by a card from the hand. Cards on the table may join as groups of the new number, but never help to raise it. Either side may add a group of the same number, which fixes the number for good. The last to change a build owns it. | Main |
| Leaving a card | Not while you own a build. An owner may not play the last card that takes it on anything else. | Main |
| `sweeps` | 1 point each, or nothing. | Nothing: Main. 1 point: Variation, “many people” |
| Last cards | What is left on the table goes to the side that took last. It is no sweep. | Main |
| `target` | 21, 11 or one deal. The higher score wins when both get there, and level plays on. | 21: Main. 11: Variation, where only the difference of a deal is scored, which we do not do. One deal: Ours |

### Cribbage

| Rule | As played | Pagat |
|---|---|---|
| Deal | Six cards each, two laid away to the dealer's crib. The deal changes sides each time. | Main |
| Starter | A jack is 2 for the dealer. | Main |
| The play | The player who did not deal begins. Up to 31. Fifteen 2, thirty-one 2, pairs 2, 6 and 12, runs in any order, and 1 for the last card under 31, never on top of a thirty-one. After that the other player begins, if they have a card. | Main |
| The count | Fifteens, pairs, runs, flush of four or five, one for nobs. The crib needs all five for a flush. The dealer's hand comes second and the crib last. | Main |
| `target` | 121, 61 or 31. The match ends on the winning point, in the middle of anything. | 121: Main. The others: Ours |
| `counting` | The table counts, or the learner says a number first. A wrong number costs nothing. | Ours. Muggins, optional in the main text, is not played |
| Skunk | Named when the loser has 90 or less of 121, and a double skunk at 60 or less, or as much of a shorter game. It is worth nothing extra, since no stake is played for. | Variation |

### Gin Rummy

| Rule | As played | Pagat |
|---|---|---|
| Deal | Ten cards each and one turned up. The side that did not deal has first refusal, then the dealer. If both pass, the first side draws from the stock. | Main |
| Taken card | May not go straight back on the pile. | Main |
| `limit` | Knock at 10 or less, at 5 or less, or only with gin. | 10: Main. The others: Ours |
| `bonuses` | Gin 20 and undercut 10, or 25 each. | 20 and 10: Main. 25 each: Variation |
| Laying off | Only on the melds of a knocker without gin, and only by the other player. | Main |
| Undercut | Level counts as an undercut, with the bonus. | Main |
| Void deal | Two cards left in the stock and no knock. The same player deals again. The other player gets no last chance at the final discard. | Main. A last chance is a variation |
| Next deal | The winner deals. | Main. The loser, or taking turns, are variations |
| `target` | 100, 50 or one deal. | 100: Main. The others: Ours |
| Game and line bonuses | Not played. They settle how much a match is worth, and nothing here is played for a stake. | Main |

Three rows were wrong before this check: the loser dealt at gin, the gin bonuses began at 25 each, and only one skunk was named.

## Who you play against

Each character is a set of techniques that layer. A technique gives every legal move a value in points of the game. The planner adds the values up, with a weight for each, and plays the best. It then takes the topmost technique away and looks again: the first whose absence would change the move is the reason the character gives. So what is said is what decided. See [ADR 010](architecture.md#adr-010--techniques-that-add-up).

Everybody decides from a `DuelOutlook`, made from their own `DuelView`. It has no field for the other hand unless the table is face up, and a face-up table does not change what they decide.

| Game | James | William adds or has instead | Emily adds or has instead |
|---|---|---|---|
| Cassino | Takes cards and gambles on builds | Takes what scores, builds, leaves a card whose twin he holds, leaves no sweep | Leaves little for the likely reply, follows the race for cards and spades, and counts the last hand down to the end |
| Cribbage | Keeps the points as they lie, takes points in the play, keeps small cards and sets pair traps | Averages over every starter and keeps the count safe | Averages, minds whose crib it is, weighs the likely reply, sets a trap with a pair, keeps cards for the play, and changes with the place on the board |
| Gin Rummy | Takes only for a meld, throws the costliest card, usually knocks immediately but chases gin with multiple finishers and stock to spare | Keeps cards that go together and knocks while it is cheap | Counts the cards that still help, for less with every draw, and gets lighter instead. Minds what was picked up, echoes a rank that was discarded, throws cards whose neighbours are gone, and weighs a knock against the cards that would make gin |

The rules page of each game lists the techniques in words, first habits before further ones.

**Adaptive** techniques change with the match: the place on the cribbage board, the stage of a gin deal and how near the other player is to winning, the piles at Cassino. Others can be added without touching these, see [adding one](using-it.md#add-to-it).

**What they are worth.** `just bench-techniques` plays the full set against the same set with one technique less, the same cards twice with the seats changed. These measurements from 2026-12-23 predate the new James strategies. They are historical results only.

| Game | Emily wins against James | Emily wins against William | Clearly worth having | Within the noise |
|---|---|---|---|---|
| Cassino | 92% of 466 | 70% of 466 | Building, leaving little, counting down | Leaving a twin, following the race |
| Cribbage | 59% of 446 | 58% of 446 | Averaging over the starters, weighing the reply | The board, the pair trap, cards for the play |
| Gin Rummy | 66% of 406 | 59% of 406 | Taking for a meld, cards that still help | What was picked up, dead cards, the echo |

Emily is the strongest player at all three, by far at Cassino and by less at the other two, where the cards decide more. The techniques within the noise stay because good players teach them and they explain real choices. They are not proven here to win more.

Gin was improved from two papers that measured bots over thousands of games. A helpful card counts for less as the turns run out, and a knock is weighed against the number of cards that would make gin. Together with the echo they beat the Emily of the day before in 54% of 912 matches. Three ideas from the guides were not taken: holding two cards that make eleven as the dealer at cribbage, which won 50% of 280, the published target holes, since the pace of the race already says nearly the same, and baiting at gin.

**Where they come from.** The advice is common to many guides. What was read is listed under [strategy sources](provenance.md#strategy-of-the-two-player-games).

`A` asks what Emily would do with the learner's cards and why. It rests on the learner's own view. A move made after asking is not praised. Praise comes only from a `DuelJudge`, on what was known before the move, when there was a real choice.

An average that depends on cards nobody has seen is worded as one: “averages 7.7 over the 46 starters”.

## How the code is laid out

`addons/dealtales/duel/` holds what the three share. `cassino/`, `cribbage/` and `gin/` hold their rules, techniques and judges.

- `DuelGame` is one match with no scene: `check` never changes anything, `commit` makes one legal `DuelMove` and returns the `DuelEvent`s.
- `DuelPlanner` plays a `DuelProfile`, a weighted list of `DuelTechnique`s, over a `DuelOutlook`.
- `DuelSession` is pulled by the scene, one `DuelBeat` at a time. See [ADR 008](architecture.md#adr-008--a-pulled-session-for-two-player-games).
- `DuelRunner` plays a setup with no scene, for tests and for `just test-duels`.
- `DuelSetup` is how a host starts a match: rules, seed, opponent, level of commentary, lessons already given.

Tables are under `examples/duel/`, one stage per game on the shared `DuelStage`. A stage with `hosted` set leaves what comes after each deal to [the story that opened it](using-it.md#a-two-player-match-in-a-story).

## At the table

- **Where the cards are.** Cassino and gin have a small map of the 52 cards: yours, on the table, gone, and in gin those known to be across the table. It shows only what a player could remember.
- **Cassino.** Choosing a card names what it can take or build and lights the cards.
- **Cribbage.** A board with two pegs a side, a counter for the play, and a count that lights each fifteen, pair and run as it is said. “Practice counting hands” deals counting problems one after another.
- **Gin.** Melds are underlined as they form, with the deadwood beside them. “Practice discarding” asks for one discard after another. See [below](#practicing-discards).

## Practicing discards

`GinDrillSource` plays whole deals between two bots and stops where the learner's side has to discard. `GinDrill` keeps the turn only when it makes a fair question: nobody may knock, at most three cards count as right, and whoever overlooks the deciding idea picks a wrong card. Every hand, pile and pick-up could so have come up at the table, and the page shows only what the learner's side saw.

- **What is right.** Emily's choice, and any card within half a point of it by her own weighing. That is how a strong player here thinks, not a proof of the best play, so the page says what Emily would do.
- **What is said.** The reason speaks of the two cards at hand: the technique that tells them furthest apart explains (`DuelPlanner.compare`), or a card that would have broken a meld says so. A small table sets the deadwood, the cards that still help and the melds the other player could make side by side.
- **What comes next.** The seven ideas come round in a shuffled order, and a missed one returns after one other. The first drill is always about the costliest loose card. An idea that does not turn up within 160 turns gives way to another, which happens most to `dead_cards`.
- **The row.** A right answer adds to it, a wrong one ends it. An answer after a hint does neither unless it is wrong.

## Checks

`just test-duels` runs in CI too, with 200 matches. `tests/duel`, `tests/cassino`, `tests/cribbage` and `tests/gin` cover the rules, strategies and session. `just test-duels` plays generated matches and checks after every move that all 52 cards are there once, that illegal moves change nothing and that no view names a hidden card. The scripted runs `duel:cassino`, `duel:cribbage` and `duel:gin` start at the first screen, play a match through the table and compare it with a bare session.

No person has been watched learning any of these games.
