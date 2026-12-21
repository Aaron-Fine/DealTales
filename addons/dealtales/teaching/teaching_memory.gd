# SPDX-License-Identifier: MPL-2.0
class_name TeachingMemory
extends RefCounted
## What one session has already told its learner. The session owns it and
## the planner only reads it.
##
## Two lists. The concepts the learner has been through last for the whole
## session, across hands and restarts, and travel in the hand-boundary
## snapshot. The reasons already voiced last for one hand: they are cleared
## when a hand begins, also when the same hand is dealt again.

var _introduced: Array[StringName] = []
var _said: Array[String] = []


static func knowing(concepts: Array[StringName]) -> TeachingMemory:
	var memory: TeachingMemory = TeachingMemory.new()
	for concept: StringName in concepts:
		memory.introduce(concept)
	return memory


func knows(concept: StringName) -> bool:
	return _introduced.has(concept)


func introduce(concept: StringName) -> void:
	if concept != &"" and not _introduced.has(concept):
		_introduced.append(concept)


## The introduced concepts in the order they were introduced.
func introduced() -> Array[StringName]:
	return _introduced.duplicate()


func has_said(said_key: String) -> bool:
	return _said.has(said_key)


func note_said(said_key: String) -> void:
	if said_key != "" and not _said.has(said_key):
		_said.append(said_key)


func begin_hand() -> void:
	_said.clear()


## Records a delivered request: its concepts and what it said.
func note(request: TeachingRequest) -> void:
	for concept: StringName in request.concepts:
		introduce(concept)
	note_said(request.said_key)
