# SPDX-License-Identifier: MPL-2.0
class_name SetupReport
extends RefCounted
## The outcome of validating a fixture and its ruleset before play.
##
## When [method is_ok] is true, [member rules] and [member initial_state]
## are session-owned copies. Nothing in them refers back to the resources.

var errors: Array[Hearts.SetupError]:
	get:
		return _errors.duplicate()

var rules: HeartsRulesSnapshot:
	get:
		return _rules

var initial_state: HeartsState:
	get:
		return _initial_state

var concept_ids: Array[StringName]:
	get:
		return _concept_ids.duplicate()

var _errors: Array[Hearts.SetupError] = []
var _rules: HeartsRulesSnapshot
var _initial_state: HeartsState
var _concept_ids: Array[StringName] = []


func is_ok() -> bool:
	return _errors.is_empty()


func has_error(error: Hearts.SetupError) -> bool:
	return _errors.has(error)


func add_error(error: Hearts.SetupError) -> void:
	if not _errors.has(error):
		_errors.append(error)


func accept(
	accepted_rules: HeartsRulesSnapshot,
	accepted_state: HeartsState,
	accepted_concepts: Array[StringName]
) -> void:
	_rules = accepted_rules
	_initial_state = accepted_state
	_concept_ids = accepted_concepts.duplicate()
