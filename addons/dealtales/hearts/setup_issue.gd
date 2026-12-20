# SPDX-License-Identifier: MPL-2.0
class_name SetupIssue
extends RefCounted
## One reason a setup was refused. Read-only.

var error: Hearts.SetupError = Hearts.SetupError.MISSING_SETUP:
	get:
		return _error

## The setting at fault, as [HeartsSettings] names it. Empty when the
## problem is not about one setting.
var setting: StringName:
	get:
		return _setting

## The setting this one cannot be combined with. Empty unless two settings
## conflict.
var conflicts_with: StringName:
	get:
		return _conflicts_with

var _error: Hearts.SetupError = Hearts.SetupError.MISSING_SETUP
var _setting: StringName
var _conflicts_with: StringName


func _init(
	issue_error: Hearts.SetupError, issue_setting: StringName, issue_conflicts_with: StringName
) -> void:
	_error = issue_error
	_setting = issue_setting
	_conflicts_with = issue_conflicts_with


func is_conflict() -> bool:
	return _conflicts_with != &""


func _to_string() -> String:
	var text: String = str(Hearts.SetupError.find_key(_error)).to_lower()
	if _setting != &"":
		text += " %s" % _setting
	if is_conflict():
		text += " with %s" % _conflicts_with
	return text
