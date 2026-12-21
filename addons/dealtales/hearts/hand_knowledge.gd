# SPDX-License-Identifier: MPL-2.0
class_name HandKnowledge
extends RefCounted
## What a seat at the table knows beyond its own cards and the open trick:
## the public course of the hand, and its own side of the pass. Read-only.
##
## Nothing here names a card another seat still holds. The cards a seat
## passed are known to it and to the seat that received them, and to nobody
## else.

var hand_number: int:
	get:
		return _hand_number

var pass_direction: Hearts.PassDirection = Hearts.PassDirection.HOLD:
	get:
		return _pass_direction

## True while seats are still choosing their pass.
var is_passing: bool:
	get:
		return _is_passing

var hearts_broken: bool:
	get:
		return _hearts_broken

var opening_trick: bool:
	get:
		return _opening_trick

## True when [member tricks] holds every trick since the deal, so cards can
## be counted. False for a hand started from a mid-hand position, whose
## earlier tricks nobody recorded.
var is_complete_history: bool:
	get:
		return _is_complete_history

## The settled tricks of this hand, oldest first.
var tricks: Array[TrickResult]:
	get:
		return _tricks.duplicate()

## Points each seat has taken this hand, indexed by [enum Hearts.Seat].
var points_taken: Array[int]:
	get:
		return _points_taken.duplicate()

## How many cards each seat holds.
var hand_sizes: Array[int]:
	get:
		return _hand_sizes.duplicate()

## The cards this seat passed and received. Empty before the exchange and
## on a hand without a pass.
var passed: Array[PlayingCard]:
	get:
		return _passed.duplicate()

var received: Array[PlayingCard]:
	get:
		return _received.duplicate()

var _hand_number: int = 1
var _pass_direction: Hearts.PassDirection = Hearts.PassDirection.HOLD
var _is_passing: bool = false
var _hearts_broken: bool = false
var _opening_trick: bool = false
var _is_complete_history: bool = true
var _tricks: Array[TrickResult] = []
var _points_taken: Array[int] = []
var _hand_sizes: Array[int] = []
var _passed: Array[PlayingCard] = []
var _received: Array[PlayingCard] = []


func _init(number: int, direction: Hearts.PassDirection, passing: bool) -> void:
	_hand_number = number
	_pass_direction = direction
	_is_passing = passing


## The public part, read from a position and the tricks settled so far.
func with_public(state: HeartsState, settled: Array[TrickResult]) -> HandKnowledge:
	_hearts_broken = state.hearts_broken
	_opening_trick = state.opening_trick
	_tricks = settled.duplicate()
	_points_taken = state.scores()
	_hand_sizes.clear()
	for seat: Hearts.Seat in Hearts.seats():
		_hand_sizes.append(state.hand(seat).size())
	return self


## Marks the history as partial: the hand began from a mid-hand position.
func with_partial_history() -> HandKnowledge:
	_is_complete_history = false
	return self


func with_pass(
	passed_cards: Array[PlayingCard], received_cards: Array[PlayingCard]
) -> HandKnowledge:
	_passed = passed_cards.duplicate()
	_received = received_cards.duplicate()
	return self


## Every card played to a settled trick.
func played_cards() -> Array[PlayingCard]:
	var cards: Array[PlayingCard] = []
	for trick: TrickResult in _tricks:
		for play: TrickPlay in trick.plays:
			cards.append(play.card)
	return cards


func fingerprint() -> String:
	var plays: PackedStringArray = PackedStringArray()
	for card: PlayingCard in played_cards():
		plays.append(String(card.id))
	return (
		(
			"hand=%d pass=%d passing=%s broken=%s opening=%s whole=%s taken=%s sizes=%s"
			+ " played=[%s] gave=[%s] got=[%s]"
		)
		% [
			_hand_number,
			_pass_direction,
			_is_passing,
			_hearts_broken,
			_opening_trick,
			_is_complete_history,
			_points_taken,
			_hand_sizes,
			" ".join(plays),
			CardList.new(_passed).ids(),
			CardList.new(_received).ids(),
		]
	)
