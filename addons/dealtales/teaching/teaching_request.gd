# SPDX-License-Identifier: MPL-2.0
class_name TeachingRequest
extends RefCounted
## One line the planner asks the session to deliver: the typed line itself
## and what delivering it teaches. Read-only.
##
## The line already holds the key, the speaker, the typed arguments and the
## cards to raise, and all of them have passed the visibility check. The
## session presents it with the lesson's step discipline and records
## [member concepts] and [member said_key] once the learner has advanced.

enum Kind { CONCEPT = 1, REASON = 2, CUE = 3, PRAISE = 4 }

var kind: Kind = Kind.CONCEPT:
	get:
		return _kind

var line: LessonLine:
	get:
		return _line

## The concepts this line introduces.
var concepts: Array[StringName]:
	get:
		return _concepts.duplicate()

## What was said, for the repetition rule. Empty when the line is not a
## bot's reason.
var said_key: String:
	get:
		return _said_key

## What the line's claims rest on, from the [ReasonCatalogue].
var bases: Array[ReasonEntry.Ground]:
	get:
		return _bases.duplicate()

## The number of the hand this line calls a hand with no pass, or zero.
var hold_hand: int:
	get:
		return _hold_hand

var _hold_hand: int = 0
var _kind: Kind = Kind.CONCEPT
var _line: LessonLine
var _concepts: Array[StringName] = []
var _said_key: String = ""
var _bases: Array[ReasonEntry.Ground] = []


func _init(request_kind: Kind, request_line: LessonLine, taught: Array[StringName]) -> void:
	_kind = request_kind
	_line = request_line
	_concepts = taught.duplicate()
	if _concepts.size() > 0:
		_line.concept = _concepts[0]


func about_hold(hand_number: int) -> TeachingRequest:
	_hold_hand = hand_number
	return self


func saying(key: String, rests_on: Array[ReasonEntry.Ground]) -> TeachingRequest:
	_said_key = key
	_bases = rests_on.duplicate()
	return self
