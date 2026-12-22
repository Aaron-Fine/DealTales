# SPDX-License-Identifier: MPL-2.0
class_name KeepStopperRule
extends StrategyRule


func decide(seen: SeatObservation) -> PlayDecision:
	if not seen.is_void_in_led_suit():
		return null
	var book: PenaltyLedger = PenaltyLedger.threat(seen)
	if book == null or book.hearts < (3 if book.queen else 6) or not book.holder_in_play(seen):
		return null
	var others: Array[PlayingCard] = CardMemory.from_observation(seen).outstanding(
		PlayingCard.Suit.HEARTS
	)
	var safe: Array[PlayingCard] = []
	var stoppers: int = 0
	for card: PlayingCard in seen.allowed_cards():
		if not card.is_heart():
			safe.append(card)
			continue
		var cover: int = 0
		for own: PlayingCard in seen.hand:
			cover += int(own.is_heart() and own.rank < card.rank)
		for other: PlayingCard in others:
			cover -= int(other.rank > card.rank)
		stoppers += int(cover >= 0)
	if stoppers != 1 or safe.is_empty():
		return null
	var chosen: PlayingCard = highest(safe)
	return PlayDecision.new(seen.seat, chosen, Hearts.StrategyReason.KEEP_STOPPER, [chosen])
