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

## Show a remark beside the current line, or update the main line. When
## [member LessonLine.awaits_advance] is true, report the learner's advance
## through [method report_advanced] with the same step ID. When it is false
## the line stays up while the table takes input, and no report is expected.
@abstract func present_line(step_id: int, line: LessonLine) -> void


## A remark accompanies the current result without replacing it. It
## can outlast a strip update. Skip clears just the remark.
func clear_remark() -> void:
	pass


## Clear the result or prompt strip. A remark can outlast the sweep.
func dismiss_result() -> void:
	dismiss()


## Remove all lines, including any remark still resolving.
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
