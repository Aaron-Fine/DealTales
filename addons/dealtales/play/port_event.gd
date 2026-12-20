# SPDX-License-Identifier: MPL-2.0
class_name PortEvent
extends RefCounted
## One report from a port, waiting for the session to handle it. Read-only.

enum Kind {
	CARD_CHOSEN = 1,
	PLAY_ANIMATED = 2,
	PASS_CHOSEN = 3,
	PASS_ANIMATED = 4,
	TRICK_COLLECTED = 5,
	ADVANCED = 6
}

var kind: Kind = Kind.ADVANCED
var step_id: int = 0
var card_ids: Array[StringName] = []


func _init(event_kind: Kind, event_step_id: int, event_card_ids: Array[StringName] = []) -> void:
	kind = event_kind
	step_id = event_step_id
	card_ids = event_card_ids.duplicate()
