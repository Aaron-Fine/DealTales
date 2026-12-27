# SPDX-License-Identifier: MPL-2.0
class_name DuelRules
extends RefCounted
## The rules one match is played under: a value for each of the game's
## [DuelOption]s. A game copies them when it starts, so nothing changes a
## match in play. An unknown option or value is refused, never repaired.

var game: Duel.GameId = Duel.GameId.CRIBBAGE
var _options: Array[DuelOption] = []
var _values: Dictionary[StringName, int] = {}


static func of(game_id: Duel.GameId, offered: Array[DuelOption]) -> DuelRules:
	var rules: DuelRules = DuelRules.new()
	rules.game = game_id
	rules._options = offered
	for each: DuelOption in offered:
		rules._values[each.id] = each.default_value()
	return rules


func options() -> Array[DuelOption]:
	return _options.duplicate()


func option(id: StringName) -> DuelOption:
	for each: DuelOption in _options:
		if each.id == id:
			return each
	return null


func value(id: StringName) -> int:
	assert(_values.has(id), "no such option")
	return _values[id]


## Sets one option. Returns false, and changes nothing, for an option or a
## value the game does not have.
func choose(id: StringName, new_value: int) -> bool:
	var found: DuelOption = option(id)
	if found == null or not found.values.has(new_value):
		return false
	_values[id] = new_value
	return true


func copy() -> DuelRules:
	var twin: DuelRules = DuelRules.of(game, _options)
	twin._values = _values.duplicate()
	return twin


## The options that differ from the shipped convention, in words.
func changed_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for each: DuelOption in _options:
		if _values[each.id] != each.default_value():
			parts.append("%s: %s" % [each.label, each.text_of(_values[each.id])])
	return ". ".join(parts)


func to_data() -> Dictionary[String, int]:
	var data: Dictionary[String, int] = {}
	for id: StringName in _values:
		data[String(id)] = _values[id]
	return data
