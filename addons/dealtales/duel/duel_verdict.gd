# SPDX-License-Identifier: MPL-2.0
class_name DuelVerdict
extends RefCounted
## What a [DuelJudge] found: a play worth praise, or a better one that was
## there to be seen. The text states the evidence as a fact. A remark is
## never a scolding, and praise never rests on how the cards then fell.

enum Kind { NONE = 0, PRAISE = 1, REMARK = 2 }

var kind: Kind = Kind.NONE
var reason: StringName = &""
var text: String = ""
var cards: Array[PlayingCard] = []


static func none() -> DuelVerdict:
	return DuelVerdict.new()


static func of(
	verdict: Kind, key: StringName, words: String, shown: Array[PlayingCard] = []
) -> DuelVerdict:
	var made: DuelVerdict = DuelVerdict.new()
	made.kind = verdict
	made.reason = key
	made.text = words
	made.cards = shown.duplicate()
	return made
