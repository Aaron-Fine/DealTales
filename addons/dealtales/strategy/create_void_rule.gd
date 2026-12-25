# SPDX-License-Identifier: MPL-2.0
class_name CreateVoidRule
extends StrategyRule
## On lead, shed a non-penalty singleton to empty that suit. The king or
## the ace of spades is not led while the queen may still be played to it.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.has_lead():
		return null
	var singletons: Array[PlayingCard] = []
	var queen: PlayingCard = PlayingCard.of(PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN)
	var queen_gone: bool = CardMemory.from_observation(observation).is_played(queen)
	for card: PlayingCard in observation.allowed_cards():
		if card.suit == queen.suit and card.rank > queen.rank and not queen_gone:
			continue
		if observation.count_in_suit(card.suit) == 1 and not card.is_penalty_card():
			singletons.append(card)
	if singletons.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.lowest(singletons)
	var supporting: Array[PlayingCard] = [chosen]
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.CREATE_VOID, supporting)
		. about_suit(chosen.suit)
	)
