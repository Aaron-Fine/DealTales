# SPDX-License-Identifier: MPL-2.0
class_name SpendHighRule
extends StrategyRule
## Last to play and unable to go under the winning card: the trick is won
## whatever is played, so the highest card wins it and a low one is kept
## for later. The queen of spades is kept back.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.trick.size() != Hearts.SEAT_COUNT - 1 or observation.is_void_in_led_suit():
		return null
	var winner: PlayingCard = observation.current_winner().card
	var spare: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.suit != winner.suit or card.rank < winner.rank:
			return null
		if not card.is_queen_of_spades():
			spare.append(card)
	if spare.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(spare)
	var supporting: Array[PlayingCard] = [winner, chosen]
	return PlayDecision.new(observation.seat, chosen, Hearts.StrategyReason.SPEND_HIGH, supporting)
