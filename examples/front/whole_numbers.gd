# SPDX-License-Identifier: MPL-2.0
class_name WholeNumbers
extends RefCounted
## JSON has one kind of number and it holds 53 bits. The random state in a
## Hearts snapshot needs all 64, and a snapshot refuses a 4.0 where it
## wrote a 4. So whole numbers are stored as text with a mark in front,
## and come back as they were. Text that starts with the mark gets a second.

const MARK: String = "#"


static func pack(value: Variant) -> Variant:
	if value is int:
		return MARK + str(value)
	if value is String or value is StringName:
		var text: String = str(value)
		return MARK + text if text.begins_with(MARK) else text
	if value is Dictionary:
		var source: Dictionary = value
		var packed: Dictionary = {}
		for key: Variant in source:
			packed[str(key)] = pack(source[key])
		return packed
	if value is Array:
		var items: Array = value
		return items.map(pack)
	return value


static func unpack(value: Variant) -> Variant:
	if value is String:
		var text: String = value
		if not text.begins_with(MARK):
			return text
		var rest: String = text.trim_prefix(MARK)
		if rest.is_valid_int():
			return rest.to_int()
		return rest
	if value is Dictionary:
		var source: Dictionary = value
		var found: Dictionary = {}
		for key: Variant in source:
			found[key] = unpack(source[key])
		return found
	if value is Array:
		var items: Array = value
		return items.map(unpack)
	return value
