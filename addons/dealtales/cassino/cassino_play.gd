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
