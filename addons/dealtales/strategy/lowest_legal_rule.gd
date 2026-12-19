# SPDX-License-Identifier: MPL-2.0
class_name LowestLegalRule
extends StrategyRule
## The fallback: the lowest legal rank, ties broken by the stable suit
## order clubs, diamonds, spades, hearts. Applies whenever a card is legal.


func decide(observation: SeatObservation) -> PlayDecision:
	var allowed: Array[PlayingCard] = observation.allowed_cards()
	if allowed.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.lowest(allowed)
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.LOWEST_LEGAL, supporting
	)
