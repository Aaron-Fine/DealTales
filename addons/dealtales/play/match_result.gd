# SPDX-License-Identifier: MPL-2.0
class_name MatchResult
extends RefCounted
## What a host receives when a match ends, whatever its length. Read-only.
##
## The headless runner and the session build it the same way, so two runs
## of the same ruleset, deal and actions give equal [method fingerprint]s.

## The seats in table order.
var seats: Array[Hearts.Seat]:
	get:
		return Hearts.seats()

## One record per hand played, oldest first.
var hands: Array[HandRecord]:
	get:
		return _hands.duplicate()

var hands_played: int:
	get:
		return _hands.size()

var length: MatchLength:
	get:
		return _length

## Final totals, indexed by [enum Hearts.Seat].
var totals: Array[int]:
	get:
		return _totals.duplicate()

## What the match added to each seat's total.
var score_deltas: Array[int]:
	get:
		return _score_deltas.duplicate()

## The seats on the lowest total. More than one when [member is_tie].
var winners: Array[Hearts.Seat]:
	get:
		return _winners.duplicate()

## The tie fact, apart from the list of winners: true when two or more
## seats share the lowest total. No extra hand is played.
var is_tie: bool:
	get:
		return _winners.size() > 1

var cues: Array[NarrativeCue]:
	get:
		return _cues.duplicate()

var cue_ids: Array[StringName]:
	get:
		var ids: Array[StringName] = []
		for cue: NarrativeCue in _cues:
			ids.append(cue.id)
		return ids

## Where the match stands after its last hand.
var boundary: HandBoundary:
	get:
		return _boundary

var _hands: Array[HandRecord] = []
var _length: MatchLength
var _totals: Array[int] = []
var _score_deltas: Array[int] = []
var _winners: Array[Hearts.Seat] = []
var _cues: Array[NarrativeCue] = []
var _boundary: HandBoundary


func _init(
	match_hands: Array[HandRecord],
	match_length: MatchLength,
	starting_totals: Array[int],
	match_boundary: HandBoundary
) -> void:
	_hands = match_hands.duplicate()
	_length = match_length
	_boundary = match_boundary
	_totals = match_boundary.totals.duplicate()
	var lowest: int = _totals.min()
	for seat: Hearts.Seat in Hearts.seats():
		_score_deltas.append(_totals[seat] - starting_totals[seat])
		if _totals[seat] == lowest:
			_winners.append(seat)
	for record: HandRecord in _hands:
		_cues.append_array(record.cues)


func total(seat: Hearts.Seat) -> int:
	return _totals[seat]


func score_delta(seat: Hearts.Seat) -> int:
	return _score_deltas[seat]


func has_cue(kind: StringName) -> bool:
	return not cues_of(kind).is_empty()


## The cues of one kind, oldest first.
func cues_of(kind: StringName) -> Array[NarrativeCue]:
	var found: Array[NarrativeCue] = []
	for cue: NarrativeCue in _cues:
		if cue.kind == kind:
			found.append(cue)
	return found


## Every fact of the result as text, one line per hand and one for the end.
func fingerprint() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for record: HandRecord in _hands:
		lines.append(record.fingerprint())
	lines.append(
		(
			"length=%s:%d totals=%s deltas=%s winners=%s tie=%s %s"
			% [
				_length.key(),
				_length.hand_count,
				_totals,
				_score_deltas,
				_winners,
				is_tie,
				_boundary.fingerprint()
			]
		)
	)
	return "\n".join(lines)
