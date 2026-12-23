# SPDX-License-Identifier: MPL-2.0
class_name DuelCheck
extends RefCounted
## The answer to "may I do this?". A refusal carries a stable reason and a
## sentence that says what the rule wants, and the cards that show it.

var allowed: bool = false
var reason: StringName = &""
var text: String = ""
var cards: Array[PlayingCard] = []


static func yes() -> DuelCheck:
	var check: DuelCheck = DuelCheck.new()
	check.allowed = true
	return check


static func no(why: StringName, words: String, shown: Array[PlayingCard] = []) -> DuelCheck:
	var check: DuelCheck = DuelCheck.new()
	check.reason = why
	check.text = words
	check.cards = shown.duplicate()
	return check
