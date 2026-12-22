# SPDX-License-Identifier: MPL-2.0
class_name BlockMoonRule
extends StrategyRule


func decide(seen: SeatObservation) -> PlayDecision:
	if not seen.has_lead():
		return null
	var legal: Array[PlayingCard] = seen.allowed_cards()
	var safe: Array[PlayingCard] = []
	for card: PlayingCard in legal:
		if not card.is_penalty_card():
			safe.append(card)
		elif card.suit == seen.led_suit() and card.rank > seen.current_winner().card.rank:
			return null
	if safe.is_empty() or safe.size() == legal.size():
		return null
	var book: PenaltyLedger = PenaltyLedger.threat(seen)
	if (
		book == null
		or book.outstanding != 1
		or book.sole_holder != seen.current_winner().seat
		or not PenaltyLedger.winner_locked(seen)
	):
		return null
	var chosen: PlayingCard = highest(safe)
	return PlayDecision.new(seen.seat, chosen, Hearts.StrategyReason.BLOCK_MOON, [chosen])
