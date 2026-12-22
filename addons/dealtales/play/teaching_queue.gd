# SPDX-License-Identifier: MPL-2.0
extends RefCounted
## Planned lines are checked again at delivery. Only an acknowledged
## request counts as taught.

var pending: Array[TeachingRequest] = []
var spoken: TeachingRequest


func clear() -> void:
	pending.clear()
	spoken = null


func take(quiet: bool, level: Commentary.Level, score_beat: CueBeat) -> TeachingRequest:
	if quiet:
		pending.clear()
	while not pending.is_empty() and not _is_still_wanted(pending[0], level, score_beat):
		pending.pop_front()
	spoken = null if pending.is_empty() else pending.pop_front()
	return spoken


func acknowledge(memory: TeachingMemory) -> void:
	if spoken != null:
		memory.note(spoken)
		spoken = null


## True when the commentary level in force still allows a planned line:
## the planner's first rule, asked again at the moment of saying. OFF says
## nothing, RULES says the table's explanations and the weightier score
## cues, FULL says everything. A trick's result line is the table's own
## and is always said.
func _is_still_wanted(
	request: TeachingRequest, level: Commentary.Level, score_beat: CueBeat
) -> bool:
	if request.line.key == LessonLine.RESULT_TRICK_TAKEN:
		return true
	match level:
		Commentary.Level.OFF:
			return false
		Commentary.Level.FULL:
			return true
	match request.kind:
		TeachingRequest.Kind.CONCEPT:
			return true
		TeachingRequest.Kind.CUE:
			return score_beat != null and not score_beat.headline.is_minor
	return false
