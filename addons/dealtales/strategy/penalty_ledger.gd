# SPDX-License-Identifier: MPL-2.0
class_name PenaltyLedger
extends RefCounted
## Only settled cards have owners. Open penalties are no longer outstanding.
var held: Array[CardList] = [CardList.new(), CardList.new(), CardList.new(), CardList.new()]
var sole_holder: int = -1
var outstanding: int = PlayingCard.PENALTY_CARD_COUNT
var hearts: int = 0
var queen: bool = false
var open_cost: int = 0
var open_queen: bool = false


static func from_observation(seen: SeatObservation) -> PenaltyLedger:
	var book: PenaltyLedger = PenaltyLedger.new()
	if (
		seen.knowledge == null
		or not seen.knowledge.is_complete_history
		or seen.knowledge.is_passing
	):
		return null
	for trick: TrickResult in seen.knowledge.tricks:
		for card: PlayingCard in trick.penalty_cards:
			book.held[trick.winner].add(card)
			book.hearts += int(card.is_heart())
			book.queen = book.queen or card.is_queen_of_spades()
			book.outstanding -= 1
	for seat: Hearts.Seat in Hearts.seats():
		if book.held[seat].size() > 0:
			if book.sole_holder >= 0:
				book.sole_holder = -1
				break
			book.sole_holder = seat
	for play: TrickPlay in seen.trick:
		if play.card.is_penalty_card():
			book.outstanding -= 1
			book.open_queen = book.open_queen or play.card.is_queen_of_spades()
			book.open_cost += seen.rule_snapshot.penalty_for(play.card)
	return book


static func threat(seen: SeatObservation) -> PenaltyLedger:
	if (
		seen.rule_snapshot == null
		or (
			seen.rule_snapshot.policies.moon == HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
			and seen.target == 0
			and seen.hands_remaining <= 1
			and seen.totals.count(0) == Hearts.SEAT_COUNT
		)
		or seen.rule_snapshot.hand_total() == 0
	):
		return null
	var book: PenaltyLedger = from_observation(seen)
	if book == null or book.sole_holder < 0 or book.sole_holder == seen.seat:
		return null
	return book


func holder_in_play(seen: SeatObservation) -> bool:
	if seen.current_winner().seat == sole_holder:
		return true
	for play: TrickPlay in seen.trick:
		if play.seat == sole_holder:
			return false
	return not winner_locked(seen)


# The current winner cannot be overtaken by a later seat.
static func winner_locked(seen: SeatObservation) -> bool:
	if seen.trick.size() == Hearts.SEAT_COUNT - 1:
		return true
	var memory: CardMemory = CardMemory.from_observation(seen)
	if not memory.can_count:
		return false
	for card: PlayingCard in memory.outstanding(seen.led_suit()):
		if card.rank > seen.current_winner().card.rank:
			return false
	return true
