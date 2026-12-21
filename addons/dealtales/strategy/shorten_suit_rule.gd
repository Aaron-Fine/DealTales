# SPDX-License-Identifier: MPL-2.0
class_name ShortenSuitRule
extends StrategyRule
## On lead with no singleton to shed: lead the lowest card of the shorter
## of clubs and diamonds when it holds two or three cards, working toward a
## void. Clubs win a tie.

const SHORT: int = 3
const SIDE_SUITS: Array[PlayingCard.Suit] = [PlayingCard.Suit.CLUBS, PlayingCard.Suit.DIAMONDS]


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.has_lead():
		return null
	var allowed: Array[PlayingCard] = observation.allowed_cards()
	var best: Array[PlayingCard] = []
	for suit: PlayingCard.Suit in SIDE_SUITS:
		var held: Array[PlayingCard] = []
		for card: PlayingCard in observation.hand:
			if card.suit == suit:
				held.append(card)
		if held.size() < 2 or held.size() > SHORT or not allowed.has(held[0]):
			continue
		if best.is_empty() or held.size() < best.size():
			best = held
	if best.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.lowest(best)
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.SHORTEN_SUIT, best)
		. about_suit(chosen.suit)
	)
