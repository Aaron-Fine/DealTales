# SPDX-License-Identifier: MPL-2.0
class_name HeartsSetting
extends RefCounted
## One setting a host may choose on a [HeartsRuleset]. Read-only.
##
## A chooser builds itself from [method HeartsSettings.catalog] and never
## names a setting in its own code. [member id] is also the property name
## on the ruleset. Labels come from [HeartsSettingsText].

enum Kind { CHOICE = 1, NUMBER = 2 }

var id: StringName:
	get:
		return _id

## The rule the setting belongs to, for its stable key and its source.
var rule: Hearts.RuleId = Hearts.RuleId.PENALTIES:
	get:
		return _rule

var kind: Kind = Kind.CHOICE:
	get:
		return _kind

## The value the shipped standard ruleset uses.
var default_value: int:
	get:
		return _default_value

## Bounds of a NUMBER setting, both included.
var minimum: int:
	get:
		return _minimum

var maximum: int:
	get:
		return _maximum

var _id: StringName
var _rule: Hearts.RuleId = Hearts.RuleId.PENALTIES
var _kind: Kind = Kind.CHOICE
var _default_value: int
var _minimum: int = 0
var _maximum: int = 0
var _option_values: Array[int] = []
var _option_ids: Array[StringName] = []


func _init(setting_id: StringName, setting_rule: Hearts.RuleId, setting_default: int) -> void:
	_id = setting_id
	_rule = setting_rule
	_default_value = setting_default


## Makes this a CHOICE among the given enum, UNSET left out. Option IDs are
## the enum names in lower case.
func choosing(options: Dictionary) -> HeartsSetting:
	_kind = Kind.CHOICE
	for option_name: String in options:
		var value: int = options[option_name]
		if value != 0:
			_option_values.append(value)
			_option_ids.append(StringName(option_name.to_lower()))
	return self


func ranging(lowest: int, highest: int) -> HeartsSetting:
	_kind = Kind.NUMBER
	_minimum = lowest
	_maximum = highest
	return self


func is_choice() -> bool:
	return _kind == Kind.CHOICE


## False for the two point values, which the lesson ruleset also carries.
func is_policy() -> bool:
	return _rule != Hearts.RuleId.PENALTIES


## The values a CHOICE allows, in display order. Empty for a NUMBER.
func option_values() -> Array[int]:
	return _option_values.duplicate()


func has_option(value: int) -> bool:
	return _option_values.has(value)


## The stable ID of one allowed value, or empty when it is not allowed.
func option_id(value: int) -> StringName:
	var index: int = _option_values.find(value)
	return _option_ids[index] if index >= 0 else &""


## True when a ruleset may hold this value for this setting on its own.
## Conflicts between settings are judged by [HeartsSetup].
func accepts(value: int) -> bool:
	if is_choice():
		return has_option(value)
	return value >= _minimum and value <= _maximum


func value_in(ruleset: HeartsRuleset) -> int:
	var value: int = ruleset.get(_id)
	return value


## Writes the value to a ruleset the caller owns. Never call this on a
## shipped asset. Copy it first.
func apply(ruleset: HeartsRuleset, value: int) -> void:
	ruleset.set(_id, value)
