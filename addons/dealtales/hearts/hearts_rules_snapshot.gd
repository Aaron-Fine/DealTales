# SPDX-License-Identifier: MPL-2.0
class_name HeartsRulesSnapshot
extends RefCounted
## The effective rules of one session, copied from a validated ruleset.

var ruleset_id: StringName:
	get:
		return _ruleset_id

var revision: int:
	get:
		return _revision

var heart_points: int:
	get:
		return _heart_points

var queen_of_spades_points: int:
	get:
		return _queen_of_spades_points

## The named policies. All unset under the one-trick lesson ruleset.
var policies: HeartsPolicies:
	get:
		return _policies

var _ruleset_id: StringName
var _revision: int
var _heart_points: int
var _queen_of_spades_points: int
var _policies: HeartsPolicies


func _init(
	snapshot_ruleset_id: StringName,
	snapshot_revision: int,
	snapshot_heart_points: int,
	snapshot_queen_points: int,
	snapshot_policies: HeartsPolicies = null
) -> void:
	_policies = snapshot_policies if snapshot_policies != null else HeartsPolicies.new()
	_ruleset_id = snapshot_ruleset_id
	_revision = snapshot_revision
	_heart_points = snapshot_heart_points
	_queen_of_spades_points = snapshot_queen_points


func penalty_for(card: PlayingCard) -> int:
	if card.is_queen_of_spades():
		return _queen_of_spades_points
	if card.is_heart():
		return _heart_points
	return 0


## The points one hand holds before any adjustment: 26 as shipped.
func hand_total() -> int:
	return 13 * _heart_points + _queen_of_spades_points
