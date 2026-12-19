# SPDX-License-Identifier: MPL-2.0
class_name RuleResult
extends RefCounted
## What the rules say about one card for one seat. Immutable once built.
##
## The same result feeds the strategies, the table and the commit check.

## Null only when an adapter named a card that does not exist.
var card: PlayingCard:
	get:
		return _card

var seat: Hearts.Seat:
	get:
		return _seat

var allowed: bool:
	get:
		return _allowed

var rule: Hearts.RuleId = Hearts.RuleId.FOLLOW_SUIT:
	get:
		return _rule

var reason: Hearts.RuleReason = Hearts.RuleReason.OPEN_LEAD:
	get:
		return _reason

## Valid when [member has_led_suit] is true.
var led_suit: PlayingCard.Suit:
	get:
		return _led_suit

var has_led_suit: bool:
	get:
		return _has_led_suit

## Cards the audience may be shown as evidence. Empty when none applies.
var relevant_cards: Array[PlayingCard]:
	get:
		return _relevant_cards.duplicate()

var _card: PlayingCard
var _seat: Hearts.Seat
var _allowed: bool
var _rule: Hearts.RuleId = Hearts.RuleId.FOLLOW_SUIT
var _reason: Hearts.RuleReason = Hearts.RuleReason.OPEN_LEAD
var _led_suit: PlayingCard.Suit = PlayingCard.Suit.CLUBS
var _has_led_suit: bool = false
var _relevant_cards: Array[PlayingCard] = []


func _init(
	result_card: PlayingCard,
	result_seat: Hearts.Seat,
	result_allowed: bool,
	result_rule: Hearts.RuleId,
	result_reason: Hearts.RuleReason,
	result_relevant_cards: Array[PlayingCard],
	result_has_led_suit: bool = false,
	result_led_suit: PlayingCard.Suit = PlayingCard.Suit.CLUBS
) -> void:
	_card = result_card
	_seat = result_seat
	_allowed = result_allowed
	_rule = result_rule
	_reason = result_reason
	_relevant_cards = result_relevant_cards.duplicate()
	_has_led_suit = result_has_led_suit
	_led_suit = result_led_suit
