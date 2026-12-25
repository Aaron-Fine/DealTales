# SPDX-License-Identifier: MPL-2.0
class_name DuelChoice
extends RefCounted
## A move somebody would make and why. The same strategy speaks for a bot
## and for the coach, so advice is what that character would really do.
##
## [member why] may name cards still in the chooser's hand, so it is for
## the chooser, for the coach speaking to the learner about the learner's
## own cards, and for a table with the hands face up.
## [member public_why] rests only on what everyone can see once the move
## is made, and is empty when there is nothing of that kind to say.

var move: DuelMove
var reason: StringName = &""
var why: String = ""
var public_why: String = ""
## The cards the reason is about, to raise beside it.
var cards: Array[PlayingCard] = []
## True for a reason worth saying more than once.
var notable: bool = false


static func of(chosen: DuelMove, key: StringName, text: String = "") -> DuelChoice:
	var choice: DuelChoice = DuelChoice.new()
	choice.move = chosen
	choice.reason = key
	choice.why = text
	return choice
