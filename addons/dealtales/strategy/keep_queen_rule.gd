# SPDX-License-Identifier: MPL-2.0
class_name KeepQueenRule
extends StrategyRule
## Leading, or following spades with no card to duck under: play the lowest
## card that is not the queen of spades, so the seat does not hand itself
## thirteen points.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.is_void_in_led_suit():
		return null
	var others: Array[PlayingCard] = []
	var queen: PlayingCard = null
	for card: PlayingCard in observation.allowed_cards():
		if card.is_queen_of_spades():
			queen = card
		else:
			others.append(card)
	if queen == null or others.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.lowest(others)
	var supporting: Array[PlayingCard] = [queen, chosen]
	return PlayDecision.new(observation.seat, chosen, Hearts.StrategyReason.KEEP_QUEEN, supporting)
