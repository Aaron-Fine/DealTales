# SPDX-License-Identifier: MPL-2.0
class_name SafeLowLeadRule
extends StrategyRule
## On lead: play a card that cannot win. A card qualifies when another seat
## still holds a higher card of its suit and nobody holds a lower one, see
## [method CardMemory.cannot_win_if_led]. The highest such card is chosen,
## the queen of spades included: led under the ace or king, she goes to
## whoever holds it.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.has_lead():
		return null
	var memory: CardMemory = CardMemory.from_observation(observation)
	if not memory.can_count:
		return null
	var losers: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if memory.cannot_win_if_led(card):
			losers.append(card)
	if losers.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(losers)
	var supporting: Array[PlayingCard] = [chosen]
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.SAFE_LOW_LEAD, supporting)
		. about_suit(chosen.suit)
	)
