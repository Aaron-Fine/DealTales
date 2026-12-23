# SPDX-License-Identifier: MPL-2.0
class_name CassinoRulesSnapshot
extends RefCounted

var raise_own: bool:
	get:
		return _raise_own
var sweeps: bool:
	get:
		return _sweeps

var _raise_own: bool
var _sweeps: bool


func _init(can_raise: bool, count_sweeps: bool) -> void:
	_raise_own = can_raise
	_sweeps = count_sweeps
