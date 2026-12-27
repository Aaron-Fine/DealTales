# SPDX-License-Identifier: MPL-2.0
class_name CassinoBuild
extends RefCounted
## Cards on a Cassino table joined to be taken together by one card. With
## one group it is a single build and its value can still be raised. With
## more it is a multiple build and its value stands.

## Names the build for as long as it lies on the table.
var number: int = 0
var value: int = 0
## Each group adds up to [member value].
var groups: Array[Array] = []
## The side that made it or changed it last.
var owner: Duel.Seat = Duel.Seat.LEARNER


func cards() -> Array[PlayingCard]:
	var all: Array[PlayingCard] = []
	for group: Array in groups:
		all.append_array(group)
	return all


func is_multiple() -> bool:
	return groups.size() > 1


func copy() -> CassinoBuild:
	var twin: CassinoBuild = CassinoBuild.new()
	twin.number = number
	twin.value = value
	twin.owner = owner
	for group: Array in groups:
		twin.groups.append(group.duplicate())
	return twin


func _to_string() -> String:
	return "%d:%d/%d[%s]" % [number, value, owner, DuelView.ids(cards())]
