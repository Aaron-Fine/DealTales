# SPDX-License-Identifier: MPL-2.0
class_name VoidByDiscardRule
extends StrategyRule
## When void in the led suit, discard the only card of another suit if ten or higher, so a
## second suit is empty too. Hearts and the queen of spades are left to the
## rules that shed them.


func _eligible(card: PlayingCard) -> bool:
	return card.rank >= PlayingCard.Rank.TEN and not card.is_penalty_card()


func decide(observation: SeatObservation) -> PlayDecision:
	if not observation.is_void_in_led_suit():
		return null
	var singletons: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if _eligible(card) and observation.count_in_suit(card.suit) == 1:
			singletons.append(card)
	if singletons.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(singletons)
	var supporting: Array[PlayingCard] = [chosen]
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.CREATE_VOID, supporting)
		. about_suit(chosen.suit)
	)
