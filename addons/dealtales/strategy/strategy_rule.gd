# SPDX-License-Identifier: MPL-2.0
@abstract class_name StrategyRule
extends RefCounted
## One ordered rule of a strategy.

## Returns a decision when this rule applies, or null to let the next rule
## try. Only cards in [method SeatObservation.allowed_cards] may be chosen.
@abstract func decide(observation: SeatObservation) -> PlayDecision


static func lowest(cards: Array[PlayingCard]) -> PlayingCard:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	return sorted[0]


## The highest rank. Ties fall to the last suit of the stable order.
static func highest(cards: Array[PlayingCard]) -> PlayingCard:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	return sorted[sorted.size() - 1]
