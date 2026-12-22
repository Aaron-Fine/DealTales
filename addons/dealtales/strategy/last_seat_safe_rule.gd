# SPDX-License-Identifier: MPL-2.0
class_name LastSeatSafeRule
extends StrategyRule
## Last to play with no heart and no queen of spades on the table: win the
## trick with the highest card that beats it. Nobody plays after the last
## seat, so the trick costs nothing and a high card is spent safely. Unlike
## [TakeSafeTrickRule] this applies even when the seat could duck.


func decide(observation: SeatObservation) -> PlayDecision:
	var trick: Array[TrickPlay] = observation.trick
	if trick.size() != Hearts.SEAT_COUNT - 1 or observation.is_void_in_led_suit():
		return null
	for play: TrickPlay in trick:
		if play.card.is_penalty_card():
			return null
	var winner: PlayingCard = observation.current_winner().card
	var winning: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if not card.is_penalty_card() and card.suit == winner.suit and card.rank > winner.rank:
			winning.append(card)
	if winning.is_empty():
		return null
	var chosen: PlayingCard = StrategyRule.highest(winning)
	if (
		observation.knowledge != null
		and observation.knowledge.tricks.size() >= 8
		and not _has_exit(observation, chosen)
	):
		return null
	var supporting: Array[PlayingCard] = [chosen]
	return PlayDecision.new(
		observation.seat, chosen, Hearts.StrategyReason.TAKE_SAFE_TRICK, supporting
	)


func _has_exit(seen: SeatObservation, spent: PlayingCard) -> bool:
	var memory: CardMemory = CardMemory.from_observation(seen)
	for held: PlayingCard in seen.hand:
		if held != spent:
			for other: PlayingCard in memory.outstanding(held.suit):
				if other.rank > held.rank:
					return true
	return false
