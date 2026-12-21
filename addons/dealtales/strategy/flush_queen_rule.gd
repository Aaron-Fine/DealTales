# SPDX-License-Identifier: MPL-2.0
class_name FlushQueenRule
extends StrategyRule
## On lead while the queen of spades is still in another hand and every
## spade held is below her: lead the lowest spade. A spade below the queen
## cannot win a trick she is played to, and each spade lead leaves her
## holder with fewer spades to hide behind.
##
## The queen's whereabouts come from [CardMemory], so from played cards
## only. Without a complete history the rule does not apply.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.has_lead():
		return null
	if not CardMemory.from_observation(observation).queen_is_out():
		return null
	var spades: Array[PlayingCard] = []
	for card: PlayingCard in observation.hand:
		if card.suit == PlayingCard.Suit.SPADES:
			if card.rank >= PlayingCard.Rank.QUEEN:
				return null
			spades.append(card)
	if spades.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.lowest(spades)
	if not observation.allowed_cards().has(chosen):
		return null
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(observation.seat, chosen, Hearts.StrategyReason.FLUSH_QUEEN, supporting)
