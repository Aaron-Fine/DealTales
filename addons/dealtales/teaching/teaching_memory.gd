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
##
## Praise is remembered for the session and for the hand. How many praise
## lines were said and which variation each bot said last are kept for the
## session and travel in the snapshot, so the turn-taking goes on after a
## resume. How many were said in this hand is the hand's own count however
## often the hand is dealt: a restart keeps it, a snapshot taken mid-hand
## carries it, and only the next hand starts from zero.

var _introduced: Array[StringName] = []
var _said: Array[String] = []
var _praise_count: int = 0
## By the order of [constant PraiseVoices.SPEAKERS]. Zero is none yet.
var _praise_last: Array[int] = [0, 0, 0]
var _hold_told: int = 0
var _praise_in_hand: int = 0


static func knowing(concepts: Array[StringName]) -> TeachingMemory:
	var memory: TeachingMemory = TeachingMemory.new()
	for concept: StringName in concepts:
		memory.introduce(concept)
	return memory


## Takes up the praise a stored session had said. [param last] holds one
## variation per bot in the order of [constant PraiseVoices.SPEAKERS].
## [param in_hand] is how many of them were said in the hand about to be
## dealt again.
func with_praise(count: int, last: Array[int], in_hand: int = 0) -> TeachingMemory:
	_praise_count = maxi(count, 0)
	_praise_in_hand = clampi(in_hand, 0, _praise_count)
	if last.size() == _praise_last.size():
		_praise_last = last.duplicate()
	return self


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


## A hand begins, a new one or the same one dealt again.
func begin_hand() -> void:
	_said.clear()


## The hand is complete and another follows: it has its own share of praise.
func next_hand() -> void:
	_praise_in_hand = 0


## Praise lines said in the whole session.
func praise_count() -> int:
	return _praise_count


## Praise lines said in the hand in play.
func praise_in_hand() -> int:
	return _praise_in_hand


## The variation each bot said last, for the snapshot.
func praise_last() -> Array[int]:
	return _praise_last.duplicate()


## The variation a bot said last, from 1, or zero when it has said none.
func last_variant(speaker: Hearts.Speaker) -> int:
	var index: int = PraiseVoices.SPEAKERS.find(speaker)
	return _praise_last[index] if index >= 0 else 0


func note_praise(speaker: Hearts.Speaker, variant: int) -> void:
	var index: int = PraiseVoices.SPEAKERS.find(speaker)
	if index < 0:
		return
	_praise_last[index] = variant
	_praise_count += 1
	_praise_in_hand += 1


## True when the learner has been told that this hand has no pass. Kept
## when the same hand is dealt again.
func told_no_pass(hand_number: int) -> bool:
	return _hold_told == hand_number


## Records a delivered request: its concepts and what it said.
func note(request: TeachingRequest) -> void:
	if request.hold_hand > 0:
		_hold_told = request.hold_hand
	for concept: StringName in request.concepts:
		introduce(concept)
	note_said(request.said_key)
	if request.kind == TeachingRequest.Kind.PRAISE:
		note_praise(request.line.speaker, request.line.variant)
