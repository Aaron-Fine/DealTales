# Cassino: convention and shape

Created 2026-12-22 · Sources: [Pagat](https://www.pagat.com/fishing/casino.html) and [Wikipedia](https://en.wikipedia.org/wiki/Cassino_(card_game)), read 2026-12-22, summarised independently. Where they differ the policy is a setting and Pagat is the default.

Two seats: the learner and one of William, Emily or James. Cassino tests what Hearts never did: one play that uses several cards, more than one legal use of the same card, and cards that stay on the table with an owner.

## Convention

| ID | Rule |
|---|---|
| C01 | 52 cards. Four to each seat and four face up on the table. When both hands are empty deal four more each, none to the table. Six deals make a round. The non-dealer plays first. The deal alternates by round. |
| C02 | A turn plays exactly one hand card: capture, build or trail. |
| C03 | Ace counts 1, numerals their rank. A jack, queen or king captures exactly one matching loose card and does nothing else but trail. |
| C04 | A numeral N captures any selection of loose cards and builds that splits into groups of exactly N. A build of N counts whole as one group. No card is used twice. What is not selected stays. |
| C05 | A build puts the played card with loose cards into groups of N, N at most 10, with the played card in one group. The seat must still hold a card of rank N. One group is a single build, more is a multiple build. |
| C06 | A seat may raise a single build, either seat's, by its hand card alone, from M to M plus the card, if it still holds the new value. Loose groups equal to the new value may join. A multiple build never changes value. Policy: raising one's own build, allowed or not. |
| C07 | A new group of N where a build of N stands joins it. That build becomes multiple. |
| C08 | The seat that last formed, raised or joined a build owns it. An owner may not trail while it stands, and may make no play that leaves no card of its value in hand. |
| C09 | Any seat may capture any build. |
| C10 | A capture that empties the table is a sweep, worth 1. Policy: counted or not. After the last card the seat that captured last takes what is left. That is no sweep. |
| C11 | Per round: most cards 3, most spades 1, each ace 1, ten of diamonds 2, two of spades 1. A tie for cards or spades scores nobody. |
| C12 | Length: one round, or to 21 checked at the end of a round. The higher total wins. A tie plays another round. |

Invariants for generated games: 52 cards always accounted for once. Some legal play exists at every turn. No build stands when hands are empty. Round points before sweeps total 11, less 3 and 1 for ties.

## Shape

`PlayingCard`, `CardList` and the dealing generator move to `addons/dealtales/cards/`, since a second game needs them. Nothing else is shared yet. The `class_name`s stay, so no caller changes.

`addons/dealtales/cassino/` holds the ruleset, state, one evaluation for legality, the round, scoring and text. A play is a typed `CassinoPlay`: kind, hand card, loose cards, builds, value. `CassinoRules.evaluate(state, seat, play)` returns allowed or a stable reason with the cards that prove it, and `legal_plays(state, seat)` offers [bounded suggestions](../../cassino-rules.md#asking-for-plays). Table, bots and commit use the same evaluation. The concealed seat's cards reach no port.

## Teachers

| Profile | Rules in order, forced play first |
|---|---|
| Matcher | Highest single loose match, then lowest trail. |
| Combiner | Weight captures by individual points, spades and card count. Then build away from known matches, then trail cheaply. |
| Counter | Take scoring sweeps. Compare builds with captures using unseen rank counts. Avoid exposed final-deal builds. Use Combiner’s trail order. |

The [teachers and experiments](../../cassino-teaching.md) revise the original preferences. A face held to the end need not capture anything. Counting ranks helps price builds, but preferring high trails with few outstanding matches lost ground in selection.

Each profile must beat the one before it in duplicate rounds, the interval excluding zero.

## The table

Pick a hand card, then the table answers: what it can take is marked, toggling table cards shows the sum so far, and one button says in words what would happen, "Take 5 and 3 with the 8" or "Build 8, you hold the 8 of clubs". A refusal names the reason and changes nothing. If only one capture exists, picking the card selects it. Keyboard and pointer reach everything. Open and hidden play as in Hearts, with the review after the round.
