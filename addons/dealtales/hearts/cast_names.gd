# SPDX-License-Identifier: MPL-2.0
class_name CastNames
extends RefCounted
## What the three characters are called on screen.
##
## William, Emily and James are their usual names. A host whose story has
## other people at the table gives them other names here, before a table is
## built, and every text of the add-on and the examples uses those. The
## keys stay: lines are filed under them and saved matches name them.

const USUAL: Dictionary[StringName, String] = {
	&"william": "William",
	&"emily": "Emily",
	&"james": "James",
}

static var _shown: Dictionary[StringName, String] = USUAL.duplicate()
static var _pattern: RegEx


## Calls a character something else. An empty name or a key nobody has is
## refused and changes nothing. A name must not be another one's usual name.
static func rename(key: StringName, shown: String) -> bool:
	if shown.is_empty() or not USUAL.has(key):
		return false
	for other: StringName in USUAL:
		if other != key and (USUAL[other] == shown or _shown[other] == shown):
			return false
	_shown[key] = shown
	_pattern = null
	return true


## Everybody has the usual name again.
static func reset() -> void:
	_shown = USUAL.duplicate()
	_pattern = null


static func of(key: StringName) -> String:
	return _shown.get(key, "")


## Whose name this is, usual or shown. Empty for anybody else.
static func key_of(name: String) -> StringName:
	for key: StringName in _shown:
		if _shown[key] == name:
			return key
	for key: StringName in USUAL:
		if USUAL[key] == name:
			return key
	return &""


## The same text with the usual names replaced by the ones shown. Doing it
## twice changes nothing more.
static func put_in(text: String) -> String:
	if _shown == USUAL:
		return text
	if _pattern == null:
		var names: Array[String] = []
		for key: StringName in _shown:
			names.append(_shown[key])
			names.append(USUAL[key])
		names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
		_pattern = RegEx.create_from_string("\\b(%s)\\b" % "|".join(PackedStringArray(names)))
	var made: String = ""
	var at: int = 0
	for hit: RegExMatch in _pattern.search_all(text):
		made += text.substr(at, hit.get_start() - at) + _shown[key_of(hit.get_string())]
		at = hit.get_end()
	return made + text.substr(at)
