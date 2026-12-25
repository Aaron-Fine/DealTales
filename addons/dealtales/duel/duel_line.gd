# SPDX-License-Identifier: MPL-2.0
class_name DuelLine
extends RefCounted
## Something said at a two-player table.

enum Kind {
	## A rule explained the first time it matters. Waits for the learner.
	LESSON = 1,
	## What a [DuelJudge] found in the learner's move. Waits.
	VERDICT = 2,
	## Why the other side makes its move. Said in passing.
	REASON = 3,
	## A character reacting to something that happened. Said in passing.
	## It has a key and no words: the host's characters supply them.
	REACTION = 4,
}

var kind: Kind = Kind.LESSON
var key: StringName = &""
## Who says it: a character by name, or the table.
var speaker: String = "Table"
## The character behind a reaction, whatever the host calls them.
var character: Duel.Character = Duel.Character.JAMES
var text: String = ""
var cards: Array[PlayingCard] = []
var is_praise: bool = false


func waits() -> bool:
	return kind == Kind.LESSON or kind == Kind.VERDICT
