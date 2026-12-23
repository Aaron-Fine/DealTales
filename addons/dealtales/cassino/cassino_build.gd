# SPDX-License-Identifier: MPL-2.0
class_name CassinoBuild
extends RefCounted
## Replace a build on every change so a stale selection cannot name its successor.

var value: int
var groups: Array[CardList]
var owner: int
var multiple: bool:
	get:
		return groups.size() > 1


func _init(target: int, parts: Array[CardList], seat: int) -> void:
	value = target
	groups = parts
	owner = seat


func cards() -> Array[PlayingCard]:
	var result: Array[PlayingCard] = []
	for group: CardList in groups:
		result.append_array(group.cards())
	return result
