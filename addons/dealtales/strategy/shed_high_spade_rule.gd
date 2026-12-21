# SPDX-License-Identifier: MPL-2.0
class_name ShedHighSpadeRule
extends StrategyRule
## Void in the led suit while the queen of spades is still in another
## hand: discard the ace or king of spades, the two cards she can be played
## under. Applies only with a complete history, see [CardMemory].


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.is_void_in_led_suit():
		return null
	if not CardMemory.from_observation(observation).queen_is_out():
		return null
	var high: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.suit == PlayingCard.Suit.SPADES and card.rank > PlayingCard.Rank.QUEEN:
			high.append(card)
	if high.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(high)
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.SHED_HIGH_SPADE, supporting
	)
