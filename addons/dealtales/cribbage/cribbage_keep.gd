# SPDX-License-Identifier: MPL-2.0
class_name CribbageKeep
extends RefCounted
## One of the fifteen ways to keep four of six cards, and what it is worth.
##
## [member hand_mean] is exact: the mean count over every starter this
## side has not seen, all equally likely. [member crib_mean] is an
## estimate: the mean crib two ranks make with three cards drawn at random
## from the rest of the deck, suits left out. The other side chooses what
## it lays away, so real cribs differ.

## Mean crib by the order of the two cards laid away, ace to king. Worked
## out over every group of three further ranks by the script kept in
## tools/crib_means.py.
const CRIB_MEANS: Array[float] = [
	5.49,
	4.40,
	4.52,
	5.43,
	5.69,
	4.22,
	4.04,
	4.08,
	4.00,
	3.91,
	3.92,
	3.81,
	3.70,
	4.40,
	5.79,
	6.80,
	4.80,
	5.72,
	4.32,
	4.24,
	4.19,
	4.09,
	4.03,
	4.03,
	3.92,
	3.82,
	4.52,
	6.80,
	6.12,
	5.45,
	6.38,
	4.23,
	4.31,
	4.25,
	4.07,
	4.10,
	4.11,
	4.00,
	3.89,
	5.43,
	4.80,
	5.45,
	6.10,
	6.95,
	4.92,
	4.14,
	4.26,
	4.16,
	4.10,
	4.11,
	4.00,
	3.89,
	5.69,
	5.72,
	6.38,
	6.95,
	8.96,
	7.05,
	6.37,
	5.71,
	5.69,
	6.98,
	6.99,
	6.88,
	6.77,
	4.22,
	4.32,
	4.23,
	4.92,
	7.05,
	6.25,
	5.50,
	4.86,
	5.53,
	3.80,
	3.80,
	3.69,
	3.59,
	4.04,
	4.24,
	4.31,
	4.14,
	6.37,
	5.50,
	6.07,
	6.72,
	4.31,
	3.68,
	3.75,
	3.64,
	3.53,
	4.08,
	4.19,
	4.25,
	4.26,
	5.71,
	4.86,
	6.72,
	5.60,
	4.89,
	4.26,
	3.67,
	3.62,
	3.52,
	4.00,
	4.09,
	4.07,
	4.16,
	5.69,
	5.53,
	4.31,
	4.89,
	5.49,
	4.80,
	4.21,
	3.51,
	3.46,
	3.91,
	4.03,
	4.10,
	4.10,
	6.98,
	3.80,
	3.68,
	4.26,
	4.80,
	5.43,
	4.78,
	4.07,
	3.37,
	3.92,
	4.03,
	4.11,
	4.11,
	6.99,
	3.80,
	3.75,
	3.67,
	4.21,
	4.78,
	5.43,
	4.74,
	4.03,
	3.81,
	3.92,
	4.00,
	4.00,
	6.88,
	3.69,
	3.64,
	3.62,
	3.51,
	4.07,
	4.74,
	5.21,
	3.93,
	3.70,
	3.82,
	3.89,
	3.89,
	6.77,
	3.59,
	3.53,
	3.52,
	3.46,
	3.37,
	4.03,
	3.93,
	4.99,
]

var away: Array[PlayingCard] = []
var kept: Array[PlayingCard] = []
var hand_mean: float = 0.0
var crib_mean: float = 0.0
## The hand's mean with the crib's added for the dealer and taken off for
## the other side.
var worth: float = 0.0
## The count with each starter this side has not seen.
var counts: PackedInt32Array = PackedInt32Array()


## How often the hand counts at least [param points], from 0 to 1.
func chance_of(points: int) -> float:
	var enough: int = 0
	for count: int in counts:
		enough += 1 if count >= points else 0
	return float(enough) / maxi(1, counts.size())


## The same estimate for one selection on the table or every choice in the planner.
static func estimate(
	six: Array[PlayingCard], two: Array[PlayingCard], is_dealer: bool
) -> CribbageKeep:
	return _estimate(six, two, is_dealer, _unseen(six))


static func _unseen(six: Array[PlayingCard]) -> Array[PlayingCard]:
	var unseen: Array[PlayingCard] = []
	for card: PlayingCard in PlayingCard.deck():
		if not six.has(card):
			unseen.append(card)
	return unseen


static func _estimate(
	six: Array[PlayingCard], two: Array[PlayingCard], is_dealer: bool, unseen: Array[PlayingCard]
) -> CribbageKeep:
	var keep: CribbageKeep = CribbageKeep.new()
	keep.away = two.duplicate()
	for card: PlayingCard in six:
		if not keep.away.has(card):
			keep.kept.append(card)
	var sum: int = 0
	for starter: PlayingCard in unseen:
		keep.counts.append(CribbageCount.points_of(keep.kept, starter, false))
		sum += keep.counts[-1]
	keep.hand_mean = float(sum) / unseen.size()
	keep.crib_mean = crib_mean_of(keep.away)
	keep.worth = keep.hand_mean + (keep.crib_mean if is_dealer else -keep.crib_mean)
	return keep


## Every keep of six cards, the best first. [param by_worth] sorts by
## [member worth], else by [member hand_mean].
static func all_of(
	six: Array[PlayingCard], is_dealer: bool, by_worth: bool = true
) -> Array[CribbageKeep]:
	var unseen: Array[PlayingCard] = _unseen(six)
	var keeps: Array[CribbageKeep] = []
	for first: int in range(six.size()):
		for second: int in range(first + 1, six.size()):
			keeps.append(_estimate(six, [six[first], six[second]], is_dealer, unseen))
	if by_worth:
		keeps.sort_custom(_worth_more)
	else:
		keeps.sort_custom(_counts_more)
	return keeps


static func crib_mean_of(two: Array[PlayingCard]) -> float:
	return CRIB_MEANS[(DuelGame.order(two[0]) - 1) * 13 + DuelGame.order(two[1]) - 1]


static func _worth_more(left: CribbageKeep, right: CribbageKeep) -> bool:
	if not is_equal_approx(left.worth, right.worth):
		return left.worth > right.worth
	return DuelView.ids(left.away) < DuelView.ids(right.away)


static func _counts_more(left: CribbageKeep, right: CribbageKeep) -> bool:
	if not is_equal_approx(left.hand_mean, right.hand_mean):
		return left.hand_mean > right.hand_mean
	return DuelView.ids(left.away) < DuelView.ids(right.away)
