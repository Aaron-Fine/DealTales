# SPDX-License-Identifier: MPL-2.0
class_name PlayDecision
extends RefCounted
## A chosen legal card with the reason it was chosen. Read-only.
##
## The reason is a preference. It never grants permission. Legality comes
## from the rules alone.

var seat: Hearts.Seat:
	get:
		return _seat

var card: PlayingCard:
	get:
		return _card

var reason: Hearts.StrategyReason = Hearts.StrategyReason.LOWEST_LEGAL:
	get:
		return _reason

## Cards from the seat's own hand and the public trick that support the
## reason, in the order a line should show them.
var supporting_cards: Array[PlayingCard]:
	get:
		return _supporting_cards.duplicate()

var _seat: Hearts.Seat
var _card: PlayingCard
var _reason: Hearts.StrategyReason = Hearts.StrategyReason.LOWEST_LEGAL
var _supporting_cards: Array[PlayingCard] = []


func _init(
	decision_seat: Hearts.Seat,
	decision_card: PlayingCard,
	decision_reason: Hearts.StrategyReason,
	decision_supporting_cards: Array[PlayingCard]
) -> void:
	_seat = decision_seat
	_card = decision_card
	_reason = decision_reason
	_supporting_cards = decision_supporting_cards.duplicate()
