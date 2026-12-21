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

## The seat the reason is about, for example the seat that showed a void.
## Valid when [member has_subject_seat] is true.
var subject_seat: Hearts.Seat:
	get:
		return _subject_seat

var has_subject_seat: bool:
	get:
		return _has_subject_seat

## The suit the reason is about, for example the suit being emptied. Valid
## when [member has_subject_suit] is true.
var subject_suit: PlayingCard.Suit:
	get:
		return _subject_suit

var has_subject_suit: bool:
	get:
		return _has_subject_suit

var _seat: Hearts.Seat
var _card: PlayingCard
var _subject_seat: Hearts.Seat = Hearts.Seat.WILLIAM
var _has_subject_seat: bool = false
var _subject_suit: PlayingCard.Suit = PlayingCard.Suit.CLUBS
var _has_subject_suit: bool = false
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


func about_seat(subject: Hearts.Seat) -> PlayDecision:
	_subject_seat = subject
	_has_subject_seat = true
	return self


func about_suit(subject: PlayingCard.Suit) -> PlayDecision:
	_subject_suit = subject
	_has_subject_suit = true
	return self
