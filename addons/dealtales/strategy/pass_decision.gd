# SPDX-License-Identifier: MPL-2.0
class_name PassDecision
extends RefCounted
## The cards a seat chose to pass, with the reason. Read-only.
##
## Like a [PlayDecision], the reason is a preference and grants nothing.
## The rules alone say whether a pass is accepted.

var seat: Hearts.Seat:
	get:
		return _seat

var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

var reason: Hearts.StrategyReason = Hearts.StrategyReason.PASS_DANGER:
	get:
		return _reason

## Cards from the seat's own hand that support the reason, in the order a
## line should show them. The passed cards unless the strategy says more.
var supporting_cards: Array[PlayingCard]:
	get:
		return _supporting_cards.duplicate()

## The suit the reason is about, for example the suit being emptied. Valid
## when [member has_subject_suit] is true.
var subject_suit: PlayingCard.Suit:
	get:
		return _subject_suit

var has_subject_suit: bool:
	get:
		return _has_subject_suit

var _seat: Hearts.Seat
var _cards: Array[PlayingCard] = []
var _reason: Hearts.StrategyReason = Hearts.StrategyReason.PASS_DANGER
var _supporting_cards: Array[PlayingCard] = []
var _subject_suit: PlayingCard.Suit = PlayingCard.Suit.CLUBS
var _has_subject_suit: bool = false


func _init(
	decision_seat: Hearts.Seat,
	decision_cards: Array[PlayingCard],
	decision_reason: Hearts.StrategyReason
) -> void:
	_seat = decision_seat
	_cards = decision_cards.duplicate()
	_supporting_cards = decision_cards.duplicate()
	_reason = decision_reason


func supported_by(supporting: Array[PlayingCard]) -> PassDecision:
	_supporting_cards = supporting.duplicate()
	return self


func about_suit(subject: PlayingCard.Suit) -> PassDecision:
	_subject_suit = subject
	_has_subject_suit = true
	return self
