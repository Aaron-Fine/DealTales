# Teaching Cassino

## Teachers

Each teacher starts with the [bounded suggestions](cassino-rules.md#asking-for-plays).
Take the only legal play first. Otherwise apply the following preferences
in order, keeping the first suggestion on ties.

* **Matcher** takes a single loose match of the highest Cassino value.
  Failing that, trail the lowest card. When taking over a position with
  an owner duty and neither option, use the first legal play.
* **Combiner** takes the highest weighted capture, including the played card.
  Then build for the greatest weight unless the opponent owns a build
  of that value and therefore holds a match. Otherwise trail the card with
  the lowest sum of value and weight.
* **Counter** takes a scoring sweep first. Then compare captures and builds
  on one scale. A capture earns its weight. A build earns 30 plus half
  its weight rounded down, less 12 per unseen card of its target value.
  Avoid building into a known match, including any unseen match in deal six.
  Trail as Combiner does when the best build scores worse than the trail
  on the implementation scale (a trail scores minus 10000 less its value
  and weight). Only an owner duty can force a known exposed build.

Weight gives 100 per individual scoring point, one per card and three
extra per spade. This lets two aces compete with the ten of diamonds.
Building can beat a small capture while another scoring opportunity remains.
A counted build can still be raised. A trail with no outstanding match can
still be taken in a sum. There is no automatic last-face hold or speculative
sweep avoidance. The identity of the last capturer determines residue.

### What the teacher can know

`CassinoObservation` copies the active hand, table, both public capture piles,
sweeps, last capturer, settled plays, totals, rules, seat, dealer and deal.
A round begins with the non-dealer and alternates throughout, so the index
of each settled play identifies its seat and deal. Builds and plays are
shared as records replaced on change. The fingerprint includes group
boundaries, ownership, selection order and every other input. It is private.

`CassinoMemory` subtracts the teacher's hand and the public zones from four
cards per rank. The remaining count spans both hidden zones until the last
deal. The reason catalogue describes the chosen play with supporting cards.
Only the pre-commit claim check uses the full position. It checks legality,
support and each factual claim independently of the strategy. Keep private
support and sentences away from a concealed opponent.

## Duplicate rounds

Use the same mixed deck and dealer twice, exchanging profiles. Alternate
dealer by absolute index. For each index subtract B's points from A's across
both rounds and divide by two. Report the mean plus or minus 1.96 sample
standard errors across independent pairs. Positive favors A.

Tuning indices 10000–10399 gave Counter against Combiner +0.1113 for
capture first, +0.5000 for competing builds and +0.5725 with final-deal
exposure checked. Selection indices 20000–20599 gave +0.5675 with all
three preferences below. Changing one at a time gave +0.5208 without
sweep priority, −0.5158 without competitive builds and +0.9608 without
preferring high trails with few unseen matches. Drop that trail preference.
These comparisons guide selection and do not establish individual effects.

| Held-out mixed seed indices | A minus B | Points per round | Paired 95% interval |
|---|---|---:|---:|
| 30000–30599 | Combiner minus Matcher | +7.8292 | +7.6433 to +8.0151 |
| 30000–30599 | Counter minus Combiner | +1.1267 | +0.8875 to +1.3658 |

```sh
TEST_JOBS=1 python3 tools/dev.py compare-strategies --cassino combiner matcher 600 30000
TEST_JOBS=1 python3 tools/dev.py compare-strategies --cassino counter combiner 600 30000
```

Strategy comes from the [project design](superpowers/specs/2026-12-22-cassino-design.md)
and the experiments above. See [provenance](provenance.md#cassino).
