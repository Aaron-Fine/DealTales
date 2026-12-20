# SPDX-License-Identifier: MPL-2.0
class_name DuckRule
extends StrategyRule
## When following suit with a card below the one that is winning, play the
## highest such card. It loses the trick and spends the most rank doing so.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.has_lead() or observation.is_void_in_led_suit():
		return null
	var winner: PlayingCard = observation.current_winner().card
	var losing: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.suit == winner.suit and card.rank < winner.rank:
			losing.append(card)
	if losing.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(losing)
	var supporting: Array[PlayingCard] = [winner, chosen]
	return PlayDecision.new(observation.seat, chosen, Hearts.StrategyReason.DUCK_UNDER, supporting)
