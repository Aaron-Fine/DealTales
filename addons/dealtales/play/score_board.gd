# SPDX-License-Identifier: MPL-2.0
class_name ScoreBoard
extends RefCounted
## The public score of a finished hand and the match so far. Read-only.
## Every array is indexed by [enum Hearts.Seat].

var hand_number: int:
	get:
		return _hand_number

## What each seat took in the hand, before any adjustment.
var taken: Array[int]:
	get:
		return _score.raw

## What the hand adds to each seat's total.
var points: Array[int]:
	get:
		return _score.points

var has_shooter: bool:
	get:
		return _score.has_shooter

## Meaningful only when [member has_shooter] is true.
var shooter: Hearts.Seat:
	get:
		return _score.shooter

var totals_before: Array[int]:
	get:
		return _totals_before.duplicate()

var totals_after: Array[int]:
	get:
		return _totals_after.duplicate()

## True when this hand ended the match.
var match_over: bool:
	get:
		return _match_over

## The seats on the lowest total so far. The winners when
## [member match_over] is true.
var leaders: Array[Hearts.Seat]:
	get:
		return _leaders.duplicate()

var is_tie: bool:
	get:
		return _leaders.size() > 1

var trick_costs: Array[int]:
	get:
		return _costs.duplicate()

var _costs: Array[int] = []
var _hand_number: int
var _score: HandScore
var _totals_before: Array[int] = []
var _totals_after: Array[int] = []
var _match_over: bool
var _leaders: Array[Hearts.Seat] = []


func _init(record: HandRecord, before: Array[int], is_last_hand: bool) -> void:
	_hand_number = record.hand_number
	_score = record.score
	for trick: TrickResult in record.tricks:
		_costs.append(trick.points if Hearts.is_learner(trick.winner) else 0)
	_totals_before = before.duplicate()
	_totals_after = record.totals_after
	_match_over = is_last_hand
	var lowest: int = _totals_after.min()
	for seat: Hearts.Seat in Hearts.seats():
		if _totals_after[seat] == lowest:
			_leaders.append(seat)


func placement(seat: Hearts.Seat) -> String:
	var totals: Array[int] = _totals_after
	var rank: int = 0
	for total: int in totals:
		if total < totals[seat]:
			rank += 1
	var verb: String = "placed" if match_over else "are"
	if totals.count(totals[seat]) > 1:
		verb = "tied for" if match_over else "are tied for"
	return "%s %s of 4." % [verb, ["1st", "2nd", "3rd", "4th"][rank]]
