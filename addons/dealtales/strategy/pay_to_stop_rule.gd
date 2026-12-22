# SPDX-License-Identifier: MPL-2.0
class_name PayToStopRule
extends StrategyRule


func decide(seen: SeatObservation) -> PlayDecision:
	if not seen.has_lead() or seen.is_void_in_led_suit():
		return null
	var book: PenaltyLedger = PenaltyLedger.threat(seen)
	if book == null or book.hearts < (5 if book.queen else 8) or not book.holder_in_play(seen):
		return null
	var winners: Array[PlayingCard] = []
	for card: PlayingCard in seen.allowed_cards():
		if card.rank <= seen.current_winner().card.rank:
			continue
		var cost: int = book.open_cost + seen.rule_snapshot.penalty_for(card)
		var takes_queen: bool = book.open_queen or card.is_queen_of_spades()
		if cost == 0 or cost >= seen.rule_snapshot.hand_total():
			continue
		if (
			(takes_queen and book.hearts >= 10)
			or (not takes_queen and cost * 6 <= seen.rule_snapshot.hand_total())
		):
			winners.append(card)
	if winners.is_empty():
		return null
	var chosen: PlayingCard = highest(winners)
	return PlayDecision.new(seen.seat, chosen, Hearts.StrategyReason.PAY_TO_STOP, [chosen])
