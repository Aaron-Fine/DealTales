# SPDX-License-Identifier: MPL-2.0
class_name StopMoonRule
extends StrategyRule
## Somebody else has every point so far and may be shooting the moon. One
## heart in another pile ends that. This seat then
##
## [br]- takes a trick with a heart in it when it plays last and can, unless
## the queen of spades is in it, and
## [br]- throws no heart on a trick that seat is winning, when it has
## another card to throw.
##
## Points taken are public, so any seat may notice this.

## How many points in one pile make a seat watch out.
const SUSPICIOUS: int = 6


func decide(observation: SeatObservation) -> PlayDecision:
	var collector: int = collector_of(observation)
	if collector < 0 or not observation.has_lead():
		return null
	var seat: Hearts.Seat = collector as Hearts.Seat
	var winning: TrickPlay = observation.current_winner()
	if winning.seat != seat:
		return null
	var chosen: PlayingCard = (
		_harmless(observation)
		if observation.is_void_in_led_suit()
		else _winner_of_hearts(observation, winning.card)
	)
	if chosen == null:
		return null
	var supporting: Array[PlayingCard] = [winning.card, chosen]
	return (
		PlayDecision
		. new(observation.seat, chosen, Hearts.StrategyReason.STOP_MOON, supporting)
		. about_seat(seat)
	)


## The other seat that has taken every point of the hand so far, once that
## is enough to be suspicious. Else -1.
static func collector_of(observation: SeatObservation) -> int:
	if observation.knowledge == null:
		return -1
	var taken: Array[int] = observation.knowledge.points_taken
	var found: int = -1
	for seat: Hearts.Seat in Hearts.seats():
		if seat >= taken.size() or taken[seat] == 0:
			continue
		if found >= 0 or taken[seat] < SUSPICIOUS or seat == observation.seat:
			return -1
		found = seat
	return found


## A card for a trick the collector wins: the highest that costs nothing.
func _harmless(observation: SeatObservation) -> PlayingCard:
	var plain: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if not card.is_penalty_card():
			plain.append(card)
	return null if plain.is_empty() else StrategyRule.highest(plain)


func _winner_of_hearts(observation: SeatObservation, winner: PlayingCard) -> PlayingCard:
	var hearts: int = 0
	for play: TrickPlay in observation.trick:
		if play.card.is_queen_of_spades():
			return null
		hearts += 1 if play.card.is_heart() else 0
	if hearts == 0 or observation.trick.size() != Hearts.SEAT_COUNT - 1:
		return null
	var able: Array[PlayingCard] = []
	for card: PlayingCard in observation.allowed_cards():
		if card.rank > winner.rank and not card.is_queen_of_spades():
			able.append(card)
	return null if able.is_empty() else StrategyRule.highest(able)
