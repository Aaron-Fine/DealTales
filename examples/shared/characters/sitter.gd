# SPDX-License-Identifier: MPL-2.0
class_name Sitter
extends Node2D
## A character behind the table. Its eyes follow whoever plays, and its
## mood follows what the table saw. It leans in when its turn comes, unless
## [member still] is set.

const LEAN: float = 5.0
const LEAN_SECONDS: float = 0.22

## Sits up at once and leans no more.
var still: bool = false:
	set(value):
		still = value
		if value and _move != null:
			_move.kill()
			_move = null
			position = _home
var mood: CharacterArt.Mood = CharacterArt.Mood.CALM:
	set(value):
		if mood != value:
			mood = value
			queue_redraw()

var _who: String
var _home: Vector2
var _gaze: Vector2 = Vector2(0.0, 1.0)
var _move: Tween


func _init(who: String, at: Vector2, size_by: float) -> void:
	_who = who
	_home = at
	position = at
	scale = Vector2.ONE * size_by
	name = "Sitter%s" % who


## Looks at a point of the table. Its own turn makes it lean over the cards.
func watch(point: Vector2, own_turn: bool) -> void:
	var toward: Vector2 = (point - _home).normalized()
	if toward != _gaze:
		_gaze = toward
		queue_redraw()
	var goal: Vector2 = _home + (Vector2(0.0, LEAN) if own_turn else Vector2.ZERO)
	if _move != null:
		_move.kill()
		_move = null
	if still or not is_inside_tree():
		position = goal
	elif position != goal:
		_move = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_move.tween_property(self, "position", goal, LEAN_SECONDS)


func _draw() -> void:
	CharacterArt.draw(self, SpeakerStyle.usual_name(_who), mood, _gaze, false)
