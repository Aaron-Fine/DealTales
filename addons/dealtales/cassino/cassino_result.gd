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

var canonical: CassinoPlay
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
	if why == Reason.BUILD_VALUE:
		evidence = proof.cards()
		return
	if why == Reason.FACE:
		if play.kind == CassinoPlay.Kind.BUILD:
			evidence.append(play.card)
			return
		var matched: bool = false
		for item: PlayingCard in play.loose:
			if not matched and item.rank == play.card.rank:
				matched = true
			else:
				evidence.append(item)
		for pile: CassinoBuild in play.builds:
			evidence.append_array(pile.cards())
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
