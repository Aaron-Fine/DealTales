# SPDX-License-Identifier: MPL-2.0
class_name HandRecord
extends RefCounted
## One finished hand: its deal, every accepted action, the tricks, the
## score and the cues it raised. Read-only.
##
## The deal and the actions name every card of every seat. They are for the
## host and for comparing runs. Never show them to an audience during a
## concealed match.

var hand_number: int:
	get:
		return _hand_number

## The hand's public ID, the one the audience saw and the one its cue IDs
## start with. The private replay identity is [member deal].
var hand_id: StringName:
	get:
		return _hand_id

## Null for a hand started from a mid-hand scenario.
var deal: HeartsDeal:
	get:
		return _deal

var score: HandScore:
	get:
		return _score

var actions: Array[HandAction]:
	get:
		return _actions.duplicate()

var tricks: Array[TrickResult]:
	get:
		return _tricks.duplicate()

var cues: Array[NarrativeCue]:
	get:
		return _cues.duplicate()

## Match totals once this hand was added, indexed by [enum Hearts.Seat].
var totals_after: Array[int]:
	get:
		return _totals_after.duplicate()

var _hand_number: int
var _hand_id: StringName
var _deal: HeartsDeal
var _score: HandScore
var _actions: Array[HandAction] = []
var _tricks: Array[TrickResult] = []
var _cues: Array[NarrativeCue] = []
var _totals_after: Array[int] = []


func _init(
	id: StringName, played: HeartsRound, hand_cues: Array[NarrativeCue], totals_before: Array[int]
) -> void:
	_hand_id = id
	_hand_number = played.hand_number
	_deal = played.deal
	_score = played.score
	_actions = played.actions()
	_tricks = played.tricks()
	_cues = hand_cues.duplicate()
	for seat: Hearts.Seat in Hearts.seats():
		_totals_after.append(totals_before[seat] + _score.points_for(seat))


## What this hand added to each seat's total.
func score_deltas() -> Array[int]:
	return _score.points


func fingerprint() -> String:
	var accepted: PackedStringArray = PackedStringArray()
	for action: HandAction in _actions:
		accepted.append(str(action))
	var cue_ids: PackedStringArray = PackedStringArray()
	for cue: NarrativeCue in _cues:
		cue_ids.append("%s>%d" % [cue.id, cue.recipient if cue.has_subject else -1])
	return (
		"%s #%d deal={%s} actions=[%s] raw=%s points=%s moon=%s totals=%s cues=[%s]"
		% [
			_hand_id,
			_hand_number,
			_deal.fingerprint() if _deal != null else "",
			"; ".join(accepted),
			_score.raw,
			_score.points,
			_score.shooter if _score.has_shooter else -1,
			_totals_after,
			" ".join(cue_ids),
		]
	)
