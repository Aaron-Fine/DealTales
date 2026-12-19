# SPDX-License-Identifier: MPL-2.0
class_name PreserveLowRule
extends StrategyRule
## When following with two or more cards that lose to the current winner,
## play the highest of them and keep the lower ones for later.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.has_lead() or observation.is_void_in_led_suit():
		return null
	var winner: PlayingCard = observation.current_winner().card
	var losing: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.suit == winner.suit and card.rank < winner.rank:
			losing.append(card)
	if losing.size() < 2:
		return null
	losing.sort_custom(PlayingCard.sorts_before)
	var chosen: PlayingCard = losing[losing.size() - 1]
	var supporting: Array[PlayingCard] = [winner]
	supporting.append_array(losing)
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.PRESERVE_LOW, supporting
	)
