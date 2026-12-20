# SPDX-License-Identifier: MPL-2.0
class_name DiscardHighRule
extends StrategyRule
## When void in the led suit with no penalty card to shed, discard the
## highest card. High cards win tricks nobody wants.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.is_void_in_led_suit():
		return null
	var allowed: Array[PlayingCard] = observation.allowed_cards()
	if allowed.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(allowed)
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.DISCARD_HIGH, supporting
	)
