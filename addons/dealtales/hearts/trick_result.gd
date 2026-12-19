# SPDX-License-Identifier: MPL-2.0
class_name TrickResult
extends RefCounted
## The settlement of one complete trick. Read-only.
##
## The winner and the penalty are separate facts with separate rule IDs.

var winner: Hearts.Seat:
	get:
		return _winner

var winning_card: PlayingCard:
	get:
		return _winning_card

var led_suit: PlayingCard.Suit:
	get:
		return _winning_card.suit

var plays: Array[TrickPlay]:
	get:
		return _plays.duplicate()

var penalty_cards: Array[PlayingCard]:
	get:
		return _penalty_cards.duplicate()

## Point value of each entry of [member penalty_cards], in the same order.
var penalty_values: Array[int]:
	get:
		return _penalty_values.duplicate()

var points: int:
	get:
		return _points

var winner_rule: Hearts.RuleId = Hearts.RuleId.TRICK_WINNER:
	get:
		return Hearts.RuleId.TRICK_WINNER

var winner_reason: Hearts.RuleReason = Hearts.RuleReason.HIGHEST_LED:
	get:
		return Hearts.RuleReason.HIGHEST_LED

var penalty_rule: Hearts.RuleId = Hearts.RuleId.PENALTIES:
	get:
		return Hearts.RuleId.PENALTIES

var penalty_reason: Hearts.RuleReason = Hearts.RuleReason.PENALTY_TOTAL:
	get:
		return Hearts.RuleReason.PENALTY_TOTAL

var _winner: Hearts.Seat
var _winning_card: PlayingCard
var _plays: Array[TrickPlay]
var _penalty_cards: Array[PlayingCard]
var _penalty_values: Array[int]
var _points: int


func _init(
	result_winner: Hearts.Seat,
	result_winning_card: PlayingCard,
	result_plays: Array[TrickPlay],
	result_penalty_cards: Array[PlayingCard],
	result_penalty_values: Array[int]
) -> void:
	_winner = result_winner
	_winning_card = result_winning_card
	_plays = result_plays.duplicate()
	_penalty_cards = result_penalty_cards.duplicate()
	_penalty_values = result_penalty_values.duplicate()
	_points = 0
	for value: int in _penalty_values:
		_points += value


func queen_of_spades_taken() -> bool:
	for card: PlayingCard in _penalty_cards:
		if card.is_queen_of_spades():
			return true
	return false
