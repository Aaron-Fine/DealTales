# SPDX-License-Identifier: MPL-2.0
class_name CassinoResult
extends RefCounted

enum Reason {
	OK = 0,
	TURN = 1,
	NOT_HELD = 2,
	SELECTION = 3,
	ACTION = 4,
	FACE = 5,
	GROUPS = 6,
	VALUE = 7,
	NO_MATCH = 8,
	MULTIPLE = 9,
	OWN_RAISE = 10,
	RAISE = 11,
	OWNER_TRAIL = 12,
	LAST_MATCH = 13,
	BUILD_VALUE = 14
}

var reason: Reason
var evidence: Array[PlayingCard] = []
var allowed: bool:
	get:
		return reason == Reason.OK
## Complete replacement, including any build joined automatically.
var formed: CassinoBuild


func _init(why: Reason = Reason.OK, play: CassinoPlay = null, proof: CassinoBuild = null) -> void:
	reason = why
	if play == null:
		return
	if play.card != null:
		evidence.append(play.card)
	for item: PlayingCard in play.loose:
		if item != null and not evidence.has(item):
			evidence.append(item)
	for pile: CassinoBuild in play.builds:
		if pile != null:
			evidence.append_array(pile.cards())
	if proof != null and not play.builds.has(proof):
		evidence.append_array(proof.cards())
