# SPDX-License-Identifier: MPL-2.0
class_name NarrativeCue
extends RefCounted
## One factual cue for a host story. Read-only.
##
## A cue reports what happened. It carries no judgment of skill.

const QUEEN_TAKEN: StringName = &"queen_taken"

## Stable ID, unique inside one run: trick ID, a slash, then the kind.
var id: StringName:
	get:
		return _id

var kind: StringName:
	get:
		return _kind

var recipient: Hearts.Seat:
	get:
		return _recipient

var penalty: int:
	get:
		return _penalty

var trick_id: StringName:
	get:
		return _trick_id

var _id: StringName
var _kind: StringName
var _recipient: Hearts.Seat
var _penalty: int
var _trick_id: StringName


func _init(
	cue_kind: StringName, cue_trick_id: StringName, cue_recipient: Hearts.Seat, cue_penalty: int
) -> void:
	_kind = cue_kind
	_trick_id = cue_trick_id
	_recipient = cue_recipient
	_penalty = cue_penalty
	_id = StringName("%s/%s" % [cue_trick_id, cue_kind])
