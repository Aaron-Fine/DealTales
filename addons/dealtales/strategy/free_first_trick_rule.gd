# SPDX-License-Identifier: MPL-2.0
class_name FreeFirstTrickRule
extends StrategyRule
## Nobody may play a heart or the queen of spades to the first trick, so it
## costs nothing to win. The highest card of the suit led is spent there.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.is_penalty_barred or not observation.has_lead():
		return null
	if observation.is_void_in_led_suit():
		return null
	var chosen: PlayingCard = StrategyRule.highest(observation.allowed_cards())
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.FREE_FIRST_TRICK, supporting
	)
