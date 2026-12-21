# SPDX-License-Identifier: MPL-2.0
class_name UnloadQueenRule
extends StrategyRule
## Following spades while the ace or king is already winning: play the
## queen of spades under it. She loses to the higher spade, so that seat
## takes her unless a still higher spade follows.


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.has_lead() or observation.led_suit() != PlayingCard.Suit.SPADES:
		return null
	var winner: PlayingCard = observation.current_winner().card
	if winner.rank <= PlayingCard.Rank.QUEEN:
		return null
	for card: PlayingCard in observation.allowed_cards():
		if card.is_queen_of_spades():
			var supporting: Array[PlayingCard] = [winner, card]
			return PlayDecision.new(
				observation.seat, card, Hearts.StrategyReason.UNLOAD_QUEEN, supporting
			)
	return null
