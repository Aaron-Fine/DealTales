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

## One entry per problem, naming the setting at fault and, for a conflict,
## the setting it conflicts with.
var issues: Array[SetupIssue]:
	get:
		return _issues.duplicate()

var _errors: Array[Hearts.SetupError] = []
var _issues: Array[SetupIssue] = []
var _rules: HeartsRulesSnapshot
var _initial_state: HeartsState
var _concept_ids: Array[StringName] = []


func is_ok() -> bool:
	return _errors.is_empty()


func has_error(error: Hearts.SetupError) -> bool:
	return _errors.has(error)


func add_error(error: Hearts.SetupError) -> void:
	add_issue(error, &"", &"")


## Records a problem with the setting it concerns. [param conflicts_with]
## names the other setting when two valid values cannot be combined.
func add_issue(error: Hearts.SetupError, setting: StringName, conflicts_with: StringName) -> void:
	_issues.append(SetupIssue.new(error, setting, conflicts_with))
	if not _errors.has(error):
		_errors.append(error)


## Records the session-owned rules of a setup that has no starting
## position of its own.
func accept_rules(accepted_rules: HeartsRulesSnapshot) -> void:
	_rules = accepted_rules


func accept(
	accepted_rules: HeartsRulesSnapshot,
	accepted_state: HeartsState,
	accepted_concepts: Array[StringName]
) -> void:
	_rules = accepted_rules
	_initial_state = accepted_state
	_concept_ids = accepted_concepts.duplicate()
