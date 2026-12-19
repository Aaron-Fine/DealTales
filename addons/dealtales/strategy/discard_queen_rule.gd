# SPDX-License-Identifier: MPL-2.0
class_name DiscardQueenRule
extends StrategyRule
## When void in the led suit, discard the queen of spades. An off-suit card
## cannot win the trick, so another seat takes her.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.has_lead() or not observation.is_void_in_led_suit():
		return null
	for card: PlayingCard in observation.allowed_cards():
		if card.is_queen_of_spades() and card.suit != observation.led_suit():
			var supporting: Array[PlayingCard] = [card]
			return PlayDecision.new(
				observation.seat, card, Hearts.StrategyReason.DISCARD_QUEEN, supporting
			)
	return null
