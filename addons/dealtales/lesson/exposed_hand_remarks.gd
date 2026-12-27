# SPDX-License-Identifier: MPL-2.0
class_name ExposedHandRemarks
extends RefCounted
## Face-up commentary. It runs after a decision is recorded and can only
## add a line. It never changes the decision.
##
## Every claim is checked against the whole table. A remark whose claims do
## not all hold is omitted. Call this only when every hand is face up.


static func seat_is_void(state: HeartsState, seat: Hearts.Seat, suit: PlayingCard.Suit) -> bool:
	for card: PlayingCard in state.hand(seat):
		if card.suit == suit:
			return false
	return true


static func seat_holds_queen(state: HeartsState, seat: Hearts.Seat) -> bool:
	for card: PlayingCard in state.hand(seat):
		if card.is_queen_of_spades():
			return true
	return false


## After a lead chosen to create a void, point at a later seat that is void
## in the led suit and holds the queen of spades. Returns null unless one
## seat satisfies both claims.
static func void_queen_remark(state: HeartsState, decision: PlayDecision) -> LessonLine:
	if decision.reason != Hearts.StrategyReason.CREATE_VOID or state.has_lead():
		return null
	var queen: PlayingCard = PlayingCard.of(PlayingCard.Suit.SPADES, PlayingCard.Rank.QUEEN)
	var seat: Hearts.Seat = Hearts.next_seat(decision.seat)
	while seat != decision.seat:
		var void_in_suit: bool = seat_is_void(state, seat, decision.card.suit)
		var holds_queen: bool = seat_holds_queen(state, seat)
		if void_in_suit and holds_queen:
			var evidence: Array[PlayingCard] = [decision.card, queen]
			var line: LessonLine = LessonLine.new(
				LessonLine.REMARK_VOID_HOLDS_QUEEN,
				Hearts.speaker_for(decision.seat),
				true,
				evidence
			)
			line.card = queen
			line.with_led_suit(decision.card.suit)
			return line.about_seat(seat)
		seat = Hearts.next_seat(seat)
	return null
