# SPDX-License-Identifier: MPL-2.0
class_name TakeSafeTrickRule
extends StrategyRule
## Last to play, unable to duck, and no heart or queen of spades is on the
## table: take the trick with the highest card, keeping the queen back.


func decide(observation: SeatObservation) -> PlayDecision:
	var trick: Array[TrickPlay] = observation.trick
	if trick.size() != Hearts.SEAT_COUNT - 1 or observation.is_void_in_led_suit():
		return null
	for play: TrickPlay in trick:
		if play.card.is_penalty_card():
			return null
	var safe: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if not card.is_penalty_card():
			safe.append(card)
	if safe.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(safe)
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.TAKE_SAFE_TRICK, supporting
	)
