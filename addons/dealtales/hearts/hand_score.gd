# SPDX-License-Identifier: MPL-2.0
class_name HandScore
extends RefCounted
## The score of one finished hand. Read-only.
##
## [member raw] is what each seat took. [member points] is what each seat is
## charged after the moon policy. Both are indexed by [enum Hearts.Seat].

var raw: Array[int]:
	get:
		return _raw.duplicate()

var points: Array[int]:
	get:
		return _points.duplicate()

## True when one seat took all fourteen penalty cards.
var has_shooter: bool:
	get:
		return _has_shooter

## Meaningful only when [member has_shooter] is true.
var shooter: Hearts.Seat:
	get:
		return _shooter

var rule: Hearts.RuleId = Hearts.RuleId.PENALTIES:
	get:
		return Hearts.RuleId.SHOOTING_THE_MOON if _has_shooter else Hearts.RuleId.PENALTIES

var _raw: Array[int] = []
var _points: Array[int] = []
var _has_shooter: bool
var _shooter: Hearts.Seat


func _init(
	score_raw: Array[int], score_points: Array[int], score_has_shooter: bool, moon_seat: Hearts.Seat
) -> void:
	_raw = score_raw.duplicate()
	_points = score_points.duplicate()
	_has_shooter = score_has_shooter
	_shooter = moon_seat


func raw_total() -> int:
	var total: int = 0
	for value: int in _raw:
		total += value
	return total


func points_for(seat: Hearts.Seat) -> int:
	return _points[seat]
