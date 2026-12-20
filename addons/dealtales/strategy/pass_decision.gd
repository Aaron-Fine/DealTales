# SPDX-License-Identifier: MPL-2.0
class_name PassDecision
extends RefCounted
## The cards a seat chose to pass, with the reason. Read-only.

var seat: Hearts.Seat:
	get:
		return _seat

var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

var reason: Hearts.StrategyReason = Hearts.StrategyReason.PASS_DANGER:
	get:
		return _reason

var _seat: Hearts.Seat
var _cards: Array[PlayingCard] = []
var _reason: Hearts.StrategyReason = Hearts.StrategyReason.PASS_DANGER


func _init(
	decision_seat: Hearts.Seat,
	decision_cards: Array[PlayingCard],
	decision_reason: Hearts.StrategyReason
) -> void:
	_seat = decision_seat
	_cards = decision_cards.duplicate()
	_reason = decision_reason
