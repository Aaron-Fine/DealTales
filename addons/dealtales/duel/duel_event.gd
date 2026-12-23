# SPDX-License-Identifier: MPL-2.0
class_name DuelEvent
extends RefCounted
## One thing that happened at the table, for a scene to show and a
## character to react to. Everything on it is public: an event about a
## concealed card says that a card moved and never which one.

var kind: StringName = &""
var side: Duel.Seat = Duel.Seat.LEARNER
## The cards everyone can see it is about.
var cards: Array[PlayingCard] = []
## Points scored by [member side], when it scored any.
var points: int = 0
## What happened, in a sentence.
var text: String = ""
## The table as it stood just after, as the learner may see it. Null
## when the game runs without an audience.
var view: DuelView


func _to_string() -> String:
	return "%s/%d/%d %s" % [kind, side, points, text]
