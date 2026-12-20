# SPDX-License-Identifier: MPL-2.0
class_name PassResult
extends RefCounted
## What the rules say about one seat's pass. Immutable once built.

var seat: Hearts.Seat:
	get:
		return _seat

var allowed: bool:
	get:
		return _reason == Hearts.RuleReason.PASS_ACCEPTED

var rule: Hearts.RuleId = Hearts.RuleId.PASSING:
	get:
		return Hearts.RuleId.PASSING

var reason: Hearts.RuleReason = Hearts.RuleReason.PASS_ACCEPTED:
	get:
		return _reason

## The cards as they were offered. An unknown card ID appears as null.
var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

## How many cards the convention asks for.
var required_count: int:
	get:
		return _required_count

var _seat: Hearts.Seat
var _reason: Hearts.RuleReason = Hearts.RuleReason.PASS_ACCEPTED
var _cards: Array[PlayingCard] = []
var _required_count: int


func _init(
	result_seat: Hearts.Seat,
	result_reason: Hearts.RuleReason,
	result_cards: Array[PlayingCard],
	result_required_count: int
) -> void:
	_seat = result_seat
	_reason = result_reason
	_cards = result_cards.duplicate()
	_required_count = result_required_count


## The same verdict with only those offered cards that are in
## [param held]. A line shown to the seat is built from this, so a refusal
## cannot repeat a card the seat does not hold.
func limited_to(held: Array[PlayingCard]) -> PassResult:
	var own: Array[PlayingCard] = []
	for card: PlayingCard in _cards:
		if card != null and held.has(card) and not own.has(card):
			own.append(card)
	return PassResult.new(_seat, _reason, own, _required_count)
