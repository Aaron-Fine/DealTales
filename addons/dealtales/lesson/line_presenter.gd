# SPDX-License-Identifier: MPL-2.0
@abstract class_name LinePresenter
extends RefCounted
## Port: the voice of a lesson.
##
## The session hands over a speaker, a line key and typed arguments. The
## adapter resolves the key to authored text and shows it. Highlights come
## from the session, never from the authored line.

## The learner advanced past the line presented with this step ID.
signal advanced(step_id: int)

var _highest_step_id: int = 0

## Show one line, replacing any line still on screen. When
## [member LessonLine.awaits_advance] is true, report the learner's advance
## through [method report_advanced] with the same step ID. When it is false
## the line stays up while the table takes input, and no report is expected.
@abstract func present_line(step_id: int, line: LessonLine) -> void

## Remove the line on screen, if any.
@abstract func dismiss() -> void


func report_advanced(step_id: int) -> void:
	advanced.emit(step_id)


## The highest step ID any session has used on this port. Sessions call
## this. An adapter never needs to.
func highest_step_id() -> int:
	return _highest_step_id


## Records a step ID a session is about to use, so that the next session on
## this port starts above it. Sessions call this.
func note_step_id(step_id: int) -> void:
	_highest_step_id = maxi(_highest_step_id, step_id)
