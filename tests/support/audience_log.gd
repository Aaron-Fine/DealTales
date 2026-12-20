# SPDX-License-Identifier: MPL-2.0
class_name AudienceLog
extends RefCounted
## Everything a session hands to its two ports, written out in full.
##
## Each entry is one port call: its name and every field of every object
## it carried, private fields and nested objects included, found by
## reflection. A test compares two logs entry by entry, searches one for
## private text, or checks every card in it against what the learner knew
## at that moment. Nothing here knows which fields exist, so a new field
## on a payload is covered the day it is added.

const MAX_DEPTH: int = 8

## One line of text per port call.
var entries: Array[String] = []
## The port call each entry came from, for example "table.show_table".
var sources: Array[String] = []
## Every card found in the entry, with repeats.
var cards: Array[CardList] = []
## How many plays the table had been asked to animate when the entry was
## written, the entry's own play included.
var plays_seen: Array[int] = []
## True from the entry that animates the pass on.
var pass_seen: Array[bool] = []

var _plays: int = 0
var _passed: bool = false
var _found: Array[PlayingCard] = []


## Records one port call. [param payload] holds its arguments.
func note(source: String, payload: Array[Variant]) -> void:
	if source == "table.animate_play":
		_plays += 1
	elif source == "table.animate_pass":
		_passed = true
	elif source == "table.show_table":
		# A new hand, or the same hand again after a restart.
		_plays = 0
		_passed = false
	_found = []
	var parts: PackedStringArray = PackedStringArray()
	for value: Variant in payload:
		parts.append(describe(value, 0))
	entries.append("%s(%s)" % [source, ", ".join(parts)])
	sources.append(source)
	cards.append(CardList.new(_found))
	plays_seen.append(_plays)
	pass_seen.append(_passed)


## The whole of one value as text. Objects are written field by field.
func describe(value: Variant, depth: int) -> String:
	if depth > MAX_DEPTH:
		return "..."
	if value is PlayingCard:
		var card: PlayingCard = value
		_found.append(card)
		return String(card.id)
	if value is Object:
		var object: Object = value
		return _describe_object(object, depth)
	if value is Array:
		var list: Array = value
		var items: PackedStringArray = PackedStringArray()
		for item: Variant in list:
			items.append(describe(item, depth + 1))
		return "[%s]" % " ".join(items)
	if value is Dictionary:
		var table: Dictionary = value
		var pairs: PackedStringArray = PackedStringArray()
		for key: Variant in table:
			pairs.append("%s:%s" % [str(key), describe(table[key], depth + 1)])
		return "{%s}" % " ".join(pairs)
	return str(value)


## The index of the first entry at which two logs differ, or -1.
func first_difference(other: AudienceLog) -> int:
	var shared: int = mini(entries.size(), other.entries.size())
	for index: int in range(shared):
		if entries[index] != other.entries[index]:
			return index
	return -1 if entries.size() == other.entries.size() else shared


## The index of the first entry from the given port call, or -1.
func index_of(source: String, occurrence: int = 1) -> int:
	var seen: int = 0
	for index: int in range(sources.size()):
		if sources[index] == source:
			seen += 1
			if seen == occurrence:
				return index
	return -1


## The entries that contain the text, for a failure message.
func entries_containing(text: String) -> Array[String]:
	var found: Array[String] = []
	for index: int in range(entries.size()):
		if entries[index].contains(text):
			found.append("%d %s" % [index, entries[index].left(160)])
	return found


func _describe_object(object: Object, depth: int) -> String:
	if object is CardList:
		var pile: CardList = object
		var ids: PackedStringArray = PackedStringArray()
		for card: PlayingCard in pile.cards():
			ids.append(describe(card, depth + 1))
		return "<%s>" % " ".join(ids)
	var fields: PackedStringArray = PackedStringArray()
	for property: Dictionary in object.get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var field: String = property["name"]
		fields.append("%s=%s" % [field, describe(object.get(field), depth + 1)])
	var script: Script = object.get_script()
	var type_name: String = object.get_class()
	if script != null:
		type_name = String(script.get_global_name())
	return "%s{%s}" % [type_name, " ".join(fields)]
