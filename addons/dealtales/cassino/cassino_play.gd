# SPDX-License-Identifier: MPL-2.0
class_name CassinoPlay
extends RefCounted

enum Kind { TRAIL, CAPTURE, BUILD }

var kind: Kind
var card: PlayingCard
var loose: Array[PlayingCard]
var builds: Array[CassinoBuild]
## Announced build value. Zero for trails and captures.
var value: int


func _init(
	action: Kind,
	held: PlayingCard,
	selected: Array[PlayingCard] = [],
	piles: Array[CassinoBuild] = [],
	target: int = 0
) -> void:
	kind = action
	card = held
	loose = selected.duplicate()
	builds = piles.duplicate()
	value = target


func normalized(state: CassinoState) -> CassinoPlay:
	var piles: Array[CassinoBuild] = builds.duplicate()
	if kind == Kind.BUILD:
		var joined: CassinoBuild = state.build_at(value)
		if joined != null and not piles.has(joined):
			piles.push_front(joined)
	return CassinoPlay.new(kind, card, loose, piles, value)


func same_as(other: CassinoPlay) -> bool:
	if kind != other.kind or card != other.card or value != other.value:
		return false
	if loose.size() != other.loose.size() or builds.size() != other.builds.size():
		return false
	for item: PlayingCard in loose:
		if not other.loose.has(item):
			return false
	for pile: CassinoBuild in builds:
		if not other.builds.has(pile):
			return false
	return true
