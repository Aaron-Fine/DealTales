# SPDX-License-Identifier: MPL-2.0
class_name DuelOption
extends RefCounted
## One house rule a game offers, with its values and their words. The
## first value is the one the shipped convention uses.

var id: StringName
var label: String
var description: String
var values: Array[int] = []
var texts: Array[String] = []


static func of(
	option_id: StringName,
	name: String,
	about: String,
	option_values: Array[int],
	value_texts: Array[String]
) -> DuelOption:
	var option: DuelOption = DuelOption.new()
	option.id = option_id
	option.label = name
	option.description = about
	option.values = option_values
	option.texts = value_texts
	return option


func default_value() -> int:
	return values[0]


func text_of(value: int) -> String:
	var at: int = values.find(value)
	return texts[at] if at >= 0 else ""


## The value [param steps] places along, round and round.
func stepped(value: int, steps: int) -> int:
	return values[posmod(maxi(values.find(value), 0) + steps, values.size())]
