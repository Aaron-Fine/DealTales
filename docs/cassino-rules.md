# Two-player Cassino

DealTales follows the [Cassino design](superpowers/specs/2026-12-22-cassino-design.md).
[Pagat’s Casino rules](https://www.pagat.com/fishing/casino.html) describe the
Anglo-American game, including builds and the sweep variation.
[Wikipedia’s Cassino article](https://en.wikipedia.org/wiki/Cassino_%28card_game%29)
gives context on variants. The choices below define the game here.

## Deal and play

**C01** Shuffle a standard deck once per round. Seat 1 deals first. Deal two cards
to the other seat, two face up to the table and two to the dealer. Repeat once.
The non-dealer leads. When both hands run out, repeat the deal without adding
table cards. Six deals use all 52 cards. Change dealer after each round.

**C02** Play one card per turn. Trail it face up, capture with it or put it into
a build. A possible capture never forces you to take it.

**C03** An ace counts as one. Cards from two through ten count at face value.
A jack, queen or king may trail or take exactly one loose card of the same rank.

**C04** With a number card, choose one or more complete groups of its value.
A matching build counts as one whole group. Use each card at most once and
leave everything else in place. For example, an eight can take 5 + 3 and 4 + 4
together. It can also take 5 + 2 + ace. Every selected card must fit.

## Builds

**C05** Announce a value from one to ten and keep a card of that value in hand.
Combine the played card with loose cards into one group of that value for a
single build, or several such groups for a multiple build.

**C06** Raise a single build by adding the played card alone to its value.
Keep a card of the new value. Extra loose groups may join at that value.
For example, add a two to a five-build and include a loose four and three
as a second seven. A multiple build keeps its value. Raising your own single
build is enabled by default and can be switched off.

**C07** A group matching an existing build automatically joins it, even if the
group is just the played card. The result is a multiple build.

**C08** Whoever last made, joined or raised a build owns it. While you own any
build, you cannot trail. After any play you must still hold a matching card for
each build you own.

**C09** Either seat may capture a build at its announced value.

## Settlement

**C10** Clearing the table by capture earns one sweep, including on the final
play. Sweeps score one point each by default. Turning off sweep points keeps
the count. The last capturer receives any leftover cards without another
sweep. If both seats trail throughout, all cards stay unclaimed and both score
zero.

**C11** Most cards earns three points and most spades earns one. A tied category
earns neither seat points. Each ace and the two of spades earn one each.
The ten of diamonds earns two. Before sweeps, a claimed deck yields eleven
points, less three for a card tie. With thirteen spades a spade tie cannot
occur on a fully claimed deck.

**C12** Play one round by default, or continue until at least one seat has 21
points. Compare totals only at round end. The higher total wins. A tie in
either format extends play another round.

The [headless tests](../tests/cassino/cassino_test.gd) play 200 seeded rounds
by default. Set `CASSINO_ROUNDS` above 200 for a longer run.

## Asking for plays

Use `CassinoRules.legal_plays(state, seat)` for suggestions to a player or a
[teacher](cassino-teaching.md). Submit any selection to `evaluate` before
committing it. An absent suggestion says nothing about legality.

For each held card and target, consider captures with and without a matching
build separately, and ordinary builds separately from raises. Each case
offers the empty loose selection when legal, up to 24 single groups, then
at most four distinct extra combinations. Enumerate groups depth first in
loose table order, taking earlier cards first. For a new build first complete
the hand card to the target. For each of the first four starts add the first
disjoint whole group repeatedly until none fits, searching beyond the cap
when needed. This gives maximal extensions of those partitions. Other
partitions can take more cards. A face card only offers individual matches.

The cap cannot remove the last play. Within each case the same held card
and builds settle all ownership and backing duties. Any legal nonempty
extension has a legal first group or a legal empty base. Trails are checked
separately. In particular an owner can capture a standing build with its
backing card alone.

Exact validation anchors the largest remaining rank, skips interchangeable
copies and remembers impossible remainders by rank multiplicity. Targets
stop at ten and each rank has at most four copies. A refusal highlights
unmatched cards after setting complete groups aside, preferring a single
surplus when possible. Several different repairs may work. A successful
result carries a canonical play including automatic joins. Compare these
with `same_as` to ignore selection order while retaining build identity.
