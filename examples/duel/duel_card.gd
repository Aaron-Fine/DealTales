# SPDX-License-Identifier: MPL-2.0
class_name DuelCard
extends BaseButton
## One card on a two-player table: a button with a [LessonCardFace] drawn
## on it, so the pointer, the keyboard and a screen reader use one path.

const SIZE: Vector2 = CardPicture.FULL_SIZE

var spot: DuelSpot
var face: LessonCardFace = LessonCardFace.new()
var _move: Tween


func _init() -> void:
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	face.card_size = Vector2i(SIZE)
	face.custom_minimum_size = SIZE
	face.size = SIZE
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.focus_mode = Control.FOCUS_NONE
	face.calm = true
	add_child(face)
	custom_minimum_size = SIZE
	size = SIZE
	focus_entered.connect(_ring)
	focus_exited.connect(_ring)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


## The card shown, or null for a back.
func card() -> PlayingCard:
	return spot.card if spot != null else null


## Shows what the spot says and goes there in [param seconds].
func take(new_spot: DuelSpot, seconds: float) -> void:
	var turned: bool = spot == null or spot.card != new_spot.card
	spot = new_spot
	if turned:
		face.card_resource = (
			LessonCardData.new().show_card(spot.card) if spot.card != null else null
		)
		face.queue_redraw()
	face.dimmed = spot.dimmed
	face.highlighted = spot.lit
	face.fanned = spot.fanned
	face.tag = spot.tag
	disabled = not spot.enabled
	focus_mode = Control.FOCUS_ALL if spot.enabled else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if spot.enabled else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = (
		Control.CURSOR_POINTING_HAND if spot.enabled else Control.CURSOR_ARROW
	)
	accessibility_name = (
		HeartsRuleText.card_name(spot.card) if spot.card != null else "A card face down"
	)
	accessibility_description = spot.note
	stop()
	if seconds <= 0.0 or (position == spot.at and scale == Vector2.ONE * spot.scale):
		land()
		return
	_move = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, "position", spot.at, seconds)
	_move.tween_property(self, "scale", Vector2.ONE * spot.scale, seconds)
	if turned:
		face.pivot_offset = SIZE * 0.5
		face.scale.x = 0.1
		_move.tween_property(face, "scale:x", 1.0, minf(seconds, 0.25))


func stop() -> void:
	if _move != null:
		_move.kill()
		_move = null
	face.scale = Vector2.ONE


func land() -> void:
	stop()
	position = spot.at
	scale = Vector2.ONE * spot.scale


func is_moving() -> bool:
	return _move != null and _move.is_running()


## The short shake of a card that may not do what was asked.
func refuse() -> void:
	face.refusal = 0.4


func _ring() -> void:
	face.focus_ring = has_focus()


func _hover(inside: bool) -> void:
	if not disabled:
		face.modulate = Color(1.06, 1.06, 1.02) if inside else Color.WHITE
	else:
		face.modulate = Color.WHITE
