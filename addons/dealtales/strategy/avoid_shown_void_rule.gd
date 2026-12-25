# SPDX-License-Identifier: MPL-2.0
class_name AvoidShownVoidRule
extends StrategyRule
## On lead: stay out of a suit another seat has failed to follow. That seat
## may discard anything on it, a heart or the queen of spades included. The
## lowest card of the other suits is led, keeping the queen back when
## another card will do.
##
## The void is an observation from a played card, never a look at a hand.
## The decision names the seat, the suit and the off-suit card that showed
## it.


func decide(observation: SeatObservation) -> PlayDecision:
	if observation.has_lead():
		return null
	var memory: CardMemory = CardMemory.from_observation(observation)
	var risky: Array[PlayingCard] = []
	var clean: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if memory.any_other_void(card.suit):
			risky.append(card)
		else:
			clean.append(card)
	if risky.is_empty() or clean.is_empty():
		return null
	var plain: Array[PlayingCard] = []
	for card: PlayingCard in clean:
		if not card.is_queen_of_spades():
			plain.append(card)
	# Led into spades she loses to nobody, the queen is no safe lead at all.
	if plain.is_empty() and not memory.cannot_win_if_led(clean[0]):
		return null
	var chosen: PlayingCard = StrategyRule.lowest(clean if plain.is_empty() else plain)
	var avoided: PlayingCard.Suit = risky[0].suit
	var void_seat: Hearts.Seat = memory.other_void_seat(avoided)
	var supporting: Array[PlayingCard] = [memory.void_evidence(void_seat, avoided), chosen]
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.AVOID_SHOWN_VOID, supporting)
		. about_seat(void_seat)
		. about_suit(avoided)
	)
