# SPDX-License-Identifier: MPL-2.0
class_name HandReview
extends RefCounted
## A requested look back at one scored deal. No replay identity or live state.

var hand_id: StringName
var initial: Array[CardList]
var exchange: PassExchange
var steps: Array[Step] = []
var start_index: int = 0


func _init(
	record: HandRecord, passed: PassExchange, reasons: Dictionary[PlayingCard, Reason]
) -> void:
	hand_id = record.hand_id
	initial = record.deal.hands()
	exchange = passed
	var held: Array[CardList] = record.deal.hands()
	if passed != null:
		for seat: Hearts.Seat in Hearts.seats():
			for card: PlayingCard in passed.given(seat):
				held[seat].remove(card)
				held[passed.target(seat)].add(card)
	var cost: int = 0
	for trick: TrickResult in record.tricks:
		if Hearts.is_learner(trick.winner) and trick.points > cost:
			cost = trick.points
			start_index = steps.size()
		var step: Step = Step.new()
		step.trick = trick
		for pile: CardList in held:
			step.hands.append(pile.copy())
		for play: TrickPlay in trick.plays:
			held[play.seat].remove(play.card)
			if not Hearts.is_learner(play.seat):
				step.reasons[play.seat] = reasons[play.card]
		steps.append(step)


class Step:
	var hands: Array[CardList] = []
	var trick: TrickResult
	var reasons: Dictionary[Hearts.Seat, Reason] = {}


class Reason:
	var decision: PlayDecision
	var sentence: String

	func _init(choice: PlayDecision, seen: SeatObservation) -> void:
		decision = choice
		sentence = HeartsReasonText.play_text(choice, seen)
