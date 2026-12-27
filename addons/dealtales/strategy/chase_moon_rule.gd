# SPDX-License-Identifier: MPL-2.0
class_name ChaseMoonRule
extends StrategyRule


## James takes a chance when he alone has points and can still take control.
func decide(seen: SeatObservation) -> PlayDecision:
	if seen.seat != Hearts.Seat.JAMES or seen.knowledge == null:
		return null
	var scores: Array[int] = seen.knowledge.points_taken
	if scores.size() != Hearts.SEAT_COUNT or scores[seen.seat] < StopMoonRule.SUSPICIOUS:
		return null
	for seat: Hearts.Seat in Hearts.seats():
		if seat != seen.seat and scores[seat] != 0:
			return null
	var legal: Array[PlayingCard] = seen.allowed_cards()
	if legal.size() < 2 or (seen.has_lead() and seen.is_void_in_led_suit()):
		return null
	var card: PlayingCard = StrategyRule.highest(legal)
	if (
		card.rank < PlayingCard.Rank.KING
		or (seen.has_lead() and card.rank <= seen.current_winner().card.rank)
	):
		return null
	return PlayDecision.new(seen.seat, card, Hearts.StrategyReason.CHASE_MOON, [card])
