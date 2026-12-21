# SPDX-License-Identifier: MPL-2.0
class_name MeddlingLessonTable
extends FakeTableView
## A lesson table that acts on its session from inside the bookkeeping
## call a session makes when it takes a step. Nothing sensible does this.
## The session must stay consistent all the same.

## Called once, during the step registration numbered [member at_note].
var meddle: Callable
var at_note: int = -1
var notes: int = 0


func note_step_id(step_id: int) -> void:
	super.note_step_id(step_id)
	notes += 1
	if notes == at_note and meddle.is_valid():
		var action: Callable = meddle
		meddle = Callable()
		action.call()
