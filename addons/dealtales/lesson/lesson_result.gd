# SPDX-License-Identifier: MPL-2.0
class_name LessonResult
extends RefCounted
## What a host receives when a lesson run ends. Read-only.

var fixture_id: StringName:
	get:
		return _fixture_id

var trick: TrickResult:
	get:
		return _trick

## True when the queen of spades was in the trick.
var queen_taken: bool:
	get:
		return _trick.queen_of_spades_taken()

## Who took the queen. Meaningful only when [member queen_taken] is true.
var queen_recipient: Hearts.Seat:
	get:
		return _trick.winner

## Points gained in this run, indexed by [enum Hearts.Seat].
var score_deltas: Array[int]:
	get:
		return _score_deltas.duplicate()

var cues: Array[NarrativeCue]:
	get:
		return _cues.duplicate()

var cue_ids: Array[StringName]:
	get:
		var ids: Array[StringName] = []
		for cue: NarrativeCue in _cues:
			ids.append(cue.id)
		return ids

var _fixture_id: StringName
var _trick: TrickResult
var _score_deltas: Array[int] = []
var _cues: Array[NarrativeCue] = []


func _init(
	result_fixture_id: StringName,
	result_trick: TrickResult,
	result_score_deltas: Array[int],
	result_cues: Array[NarrativeCue]
) -> void:
	_fixture_id = result_fixture_id
	_trick = result_trick
	_score_deltas = result_score_deltas.duplicate()
	_cues = result_cues.duplicate()


func score_delta(seat: Hearts.Seat) -> int:
	return _score_deltas[seat]


func has_cue(kind: StringName) -> bool:
	for cue: NarrativeCue in _cues:
		if cue.kind == kind:
			return true
	return false
