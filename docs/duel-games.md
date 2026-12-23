# Cassino, Cribbage and Gin Rummy

Added 2026-12-23 · v0.4

Three games for two under one session. The learner plays against William, Emily or James. This page holds the conventions, where each comes from, and how the code is laid out. The rules page in the game says the same with worked examples, from `DuelRulesReference`.

## Conventions

**How far these are checked.** Hardly at all, for Cassino above all. No rules page could be opened from the machine this was written on, only search excerpts. “Excerpt” means one of them states the rule, or the part named. “Not checked” means the rule was written from general knowledge and nobody has held it against a source. Check every row before a release.

The first value of an option is the default. Options are `DuelOption` records, so a chooser is built from them.

### Cassino

| Rule | As played | Checked |
|---|---|---|
| Deal | Four cards each and four face up. Four more each when both hands are empty. | Not checked |
| Points | Most cards 3, most spades 1, 10♦ 2, 2♠ 1, each ace 1. A level count of cards or spades scores for nobody. | Not checked |
| Taking | One card takes cards of its rank and groups that add up to it, as many as there are. | Not checked |
| `pictures` | A picture card takes one card of its rank, or every match. | Excerpt: picture cards have no number. Not checked: how many one takes |
| Building | A build is made for a number the builder holds and is taken whole. A build of one group may be raised by either side. The last to change it owns it. | Excerpt: the owner. Not checked: the rest |
| Leaving a card | Not while you own a build. | Not checked |
| `sweeps` | 1 point each, or nothing. | Excerpt: optional |
| Last cards | What is left on the table goes to the side that took last. It is no sweep. | Not checked |
| `target` | 21, 11 or one deal. Level at the target plays on. | Excerpt: 21, and a tie plays on |

### Cribbage

| Rule | As played | Checked |
|---|---|---|
| Deal | Six cards each, two laid away to the dealer's crib. | Excerpt: six cards |
| Starter | A jack is 2 for the dealer. | Excerpt |
| The play | Up to 31. Fifteen 2, thirty-one 2, pairs 2, 6 and 12, runs, last card 1. | Excerpt: fifteen, pair, three of a kind, runs, one for go. Not checked: thirty-one, four of a kind |
| The count | Fifteens, pairs, runs, flush of four or five, one for nobs. The crib needs all five for a flush. | Excerpt: the crib flush. Not checked: the hand flush, nobs |
| `target` | 121, 61 or 31. The match ends on the winning point. | Excerpt: 121 |
| `counting` | The table counts, or the learner says a number first. A wrong number costs nothing. There is no muggins. | This project's choice |
| Skunk | Named when it happens. It is worth nothing extra. | Excerpt: optional |

### Gin Rummy

| Rule | As played | Checked |
|---|---|---|
| Deal | Ten cards each and one turned up. The side that did not deal has first refusal, then the dealer. | Not checked |
| Taken card | May not go straight back on the pile. | Not checked |
| `limit` | Knock at 10 or less, at 5 or less, or only with gin. | Not checked |
| `bonuses` | Gin and undercut 25 each, or gin 20 and undercut 10. Sources differ. | Excerpt: gin 20 or 25, undercut 10 to 25 |
| Undercut | Level counts as an undercut, with the bonus. | Excerpt: early rules gave no bonus for a tie |
| Void deal | Two cards left in the stock and no knock. The same side deals again. | Not checked |
| Next deal | The loser deals. | Not checked |
| `target` | 100, 50 or one deal. There are no line or game bonuses. | Excerpt: 100, and a 100-point bonus we leave out |

Sources, all as search excerpts, December 2026: Pagat on [Cribbage](https://pagat.com/adders/crib6.html), [Gin Rummy](https://pagat.com/rummy/ginrummy.html) and [Casino](https://www.pagat.com/fishing/casino.html) and Wikipedia on the [rules of cribbage](https://en.wikipedia.org/wiki/Rules_of_cribbage), [Gin Rummy](https://en.wikipedia.org/wiki/Gin_rummy) and [Cassino](https://en.wikipedia.org/wiki/Cassino_(card_game)), [Official Game Rules on Gin Rummy](https://officialgamerules.org/game-rules/gin-rummy/) and [Cat's Cassino](https://catsatcards.com/Games/Cassino.html). The wording is ours.

## Who you play against

The three characters keep their ways from Hearts. William keeps things safe and simple, Emily remembers every card played face up, and James plays by feel and says so. Each decides from a `DuelView`, which has no field for the other hand unless the table is face up, and a face-up table does not change what they decide. Do not tell a learner that Emily is the stronger player at gin: the sampled matches do not show it clearly.

`A` asks what Emily would do with the learner's cards and why. It rests on the learner's own view. A move made after asking is not praised. Praise comes only from a `DuelJudge`, on what was known before the move, when there was a real choice.

An average that depends on cards nobody has seen is worded as one: “averages 7.7 over the 46 starters”.

## How the code is laid out

`addons/dealtales/duel/` holds what the three share. `cassino/`, `cribbage/` and `gin/` hold their rules, strategies and judges.

- `DuelGame` is one match with no scene: `check` never changes anything, `commit` makes one legal `DuelMove` and returns the `DuelEvent`s.
- `DuelSession` is pulled by the scene, one `DuelBeat` at a time. See [ADR 008](architecture.md#adr-008--a-pulled-session-for-two-player-games).
- `DuelRunner` plays a setup with no scene, for tests and for `just test-duels`.
- `DuelSetup` is how a host starts a match: rules, seed, opponent, level of commentary, lessons already given.

Tables are under `examples/duel/`, one stage per game on the shared `DuelStage`.

## At the table

- **Where the cards are.** Cassino and gin have a small map of the 52 cards: yours, on the table, gone, and in gin those known to be across the table. It shows only what a player could remember.
- **Cassino.** Choosing a card names what it can take or build and lights the cards.
- **Cribbage.** A board with two pegs a side, a counter for the play, and a count that lights each fifteen, pair and run as it is said. “Practice counting hands” deals counting problems one after another.
- **Gin.** Melds are underlined as they form, with the deadwood beside them.

## Checks

`tests/duel`, `tests/cassino`, `tests/cribbage` and `tests/gin` cover the rules, strategies and session. `just test-duels` plays generated matches and checks after every move that all 52 cards are there once, that illegal moves change nothing and that no view names a hidden card. The scripted runs `duel:cassino`, `duel:cribbage` and `duel:gin` start at the first screen, play a match through the table and compare it with a bare session.

No person has been watched learning any of these games.
