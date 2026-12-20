# SPDX-License-Identifier: MPL-2.0
class_name PassStrategy
extends RefCounted
## Chooses a pass from one seat's own cards: the queen of spades and the
## spades above her first, then the highest hearts, then the highest cards
## left. Ties fall to the stable suit order, so the choice is deterministic.

const QUEEN_WEIGHT: int = 300
const HIGH_SPADE_WEIGHT: int = 200
const HEART_WEIGHT: int = 100


static func choose(observation: SeatObservation, count: int) -> PassDecision:
	var ranked: Array[PlayingCard] = observation.hand
	ranked.sort_custom(_passes_before)
	return PassDecision.new(
		observation.seat, ranked.slice(0, count), Hearts.StrategyReason.PASS_DANGER
	)


static func danger(card: PlayingCard) -> int:
	if card.is_queen_of_spades():
		return QUEEN_WEIGHT
	if card.suit == PlayingCard.Suit.SPADES and card.rank > PlayingCard.Rank.QUEEN:
		return HIGH_SPADE_WEIGHT + card.rank
	if card.is_heart():
		return HEART_WEIGHT + card.rank
	return card.rank


static func _passes_before(left: PlayingCard, right: PlayingCard) -> bool:
	if danger(left) != danger(right):
		return danger(left) > danger(right)
	return left.suit < right.suit
