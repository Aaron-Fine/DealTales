# SPDX-License-Identifier: MPL-2.0
class_name CueBeat
extends RefCounted
## The cues released at one moment, grouped so a host reacts once.
## Read-only.
##
## A host reacts to [member headline] and may mention the others. It
## grants a reward only for a cue in [member fresh]: a cue whose ID the
## match has handed out before, in an earlier run of the same hand or
## before a resume, is listed in [member cues] and not in [member fresh].

## Every cue of the beat, the weightiest first.
var cues: Array[NarrativeCue]:
	get:
		return _cues.duplicate()

## The cues nobody has been handed before.
var fresh: Array[NarrativeCue]:
	get:
		return _fresh.duplicate()

## The one cue to react to: a match result before a reversal before a
## special result before the routine.
var headline: NarrativeCue:
	get:
		return _cues[0]

var release: NarrativeCue.Release = NarrativeCue.Release.AFTER_TRICK:
	get:
		return _cues[0].release

var _cues: Array[NarrativeCue] = []
var _fresh: Array[NarrativeCue] = []


## [param beat_cues] must not be empty.
func _init(beat_cues: Array[NarrativeCue], fresh_cues: Array[NarrativeCue]) -> void:
	_cues = beat_cues.duplicate()
	_cues.sort_custom(_weightier)
	for cue: NarrativeCue in _cues:
		if fresh_cues.has(cue):
			_fresh.append(cue)


func ids() -> Array[StringName]:
	var found: Array[StringName] = []
	for cue: NarrativeCue in _cues:
		found.append(cue.id)
	return found


func has_kind(kind: StringName) -> bool:
	for cue: NarrativeCue in _cues:
		if cue.kind == kind:
			return true
	return false


static func _weightier(first: NarrativeCue, second: NarrativeCue) -> bool:
	if first.weight() != second.weight():
		return first.weight() > second.weight()
	return String(first.id) < String(second.id)
