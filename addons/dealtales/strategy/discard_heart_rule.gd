# SPDX-License-Identifier: MPL-2.0
class_name DiscardHeartRule
extends StrategyRule
## When void in the led suit, discard the highest heart the rules allow.
## An off-suit card cannot win the trick.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.is_void_in_led_suit():
		return null
	var hearts: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.is_heart():
			hearts.append(card)
	if hearts.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(hearts)
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.DISCARD_HEART, supporting
	)
