# SPDX-License-Identifier: MPL-2.0
class_name DuelCard
extends BaseButton
## One card on a two-player table: a button with a [LessonCardFace] drawn
## on it, so the pointer, the keyboard and a screen reader use one path.
##
## A card that travels rises on the way, lies over the others and turns
## over at the end if its other side is to be shown. Under the pointer or
## with the focus only the artwork rises: what the pointer hits stays.

const SIZE: Vector2 = CardPicture.FULL_SIZE
const FLIP_SECONDS: float = 0.26
const LIFT: float = 9.0
const FLIGHT_Z: int = 1
const FLIP: Shader = preload("res://examples/shared/cards/card_flip.gdshader")

var spot: DuelSpot
var face: LessonCardFace = LessonCardFace.new()
## No lift, no travel, no turning over.
var still: bool = false
var _move: Tween
var _flip: Tween
var _lift: Tween
var _hovered: bool = false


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
	pivot_offset = SIZE * 0.5
	focus_entered.connect(_ring)
	focus_exited.connect(_ring)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


## The card shown, or null for a back.
func card() -> PlayingCard:
	return spot.card if spot != null else null


## Where the node of a card of this size goes, so that its corner is at
## [param at] while it turns and grows around its middle.
static func corner(at: Vector2, scaled: float) -> Vector2:
	return at - SIZE * 0.5 * (1.0 - scaled)


## Lies face down at the place it comes from.
func start_from(at: Vector2, scaled: float) -> void:
	scale = Vector2.ONE * scaled
	position = corner(at, scaled)


## Shows what the spot says and goes there in [param seconds].
func take(new_spot: DuelSpot, seconds: float) -> void:
	var fresh: bool = spot == null
	var turned: bool = (
		new_spot.card != null if fresh else (spot.card == null) != (new_spot.card == null)
	)
	var other: bool = not fresh and not turned and spot.card != new_spot.card
	spot = new_spot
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
	var from: Vector2 = position
	var from_size: float = scale.x
	var from_turn: float = rotation
	stop()
	if seconds <= 0.0:
		land()
		return
	if other:
		_show_side()
	if not turned:
		_dress()
	var goal: Vector2 = corner(spot.at, spot.scale)
	var moves: bool = from.distance_to(goal) > 0.5 or not is_equal_approx(from_size, spot.scale)
	if moves or not is_equal_approx(from_turn, spot.turn) or spot.delay > 0.0:
		_travel(from, from_size, from_turn, seconds)
	if turned:
		# It turns over as it comes in, so its face is read where it lies.
		_flip = create_tween()
		_flip.tween_interval(maxf(0.0, spot.delay + seconds - FLIP_SECONDS * 0.7))
		_flip.tween_method(_turn, 0.0, 1.0, FLIP_SECONDS)
		_flip.tween_callback(_end_flip)


## Ends what is moving, with the card's own side up.
func stop() -> void:
	for each: Tween in [_move, _flip]:
		if each != null:
			each.kill()
	_move = null
	if _flip != null:
		_flip = null
		_end_flip()
	z_index = 0
	face.height = 0.0


func land() -> void:
	stop()
	_show_side()
	_dress()
	scale = Vector2.ONE * spot.scale
	rotation = spot.turn
	position = corner(spot.at, spot.scale)
	_rise()


func is_moving() -> bool:
	return (_move != null and _move.is_running()) or (_flip != null and _flip.is_running())


## The short shake of a card that may not do what was asked.
func refuse() -> void:
	face.refusal = 0.4


func _travel(from: Vector2, from_size: float, from_turn: float, seconds: float) -> void:
	var goal: Vector2 = corner(spot.at, spot.scale)
	# A short step along the table needs no height.
	var height: float = clampf((from.distance_to(goal) - 60.0) / 240.0, 0.0, 1.0)
	z_index = FLIGHT_Z if height > 0.0 else 0
	_move = create_tween()
	if spot.delay > 0.0:
		_move.tween_interval(spot.delay)
	var fly: Callable = func(t: float) -> void:
		var air: float = sin(t * PI) * height
		position = from.lerp(goal, t)
		scale = Vector2.ONE * lerpf(from_size, spot.scale, t) * (1.0 + air * 0.1)
		rotation = lerp_angle(from_turn, spot.turn, t)
		face.height = air
	_move.tween_method(fly, 0.0, 1.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_IN_OUT if height > 0.0 else Tween.EASE_OUT
	)
	_move.tween_callback(func() -> void: z_index = 0)


## Half way round the other side comes into sight.
func _turn(t: float) -> void:
	var shader: ShaderMaterial = face.material as ShaderMaterial
	if shader == null:
		shader = ShaderMaterial.new()
		shader.shader = FLIP
		face.material = shader
	if t >= 0.5:
		_show_side()
		_dress()
	var place: Transform2D = face.get_global_transform()
	shader.set_shader_parameter("center", place * (SIZE * 0.5))
	shader.set_shader_parameter("axis", place.x.normalized())
	shader.set_shader_parameter("turned", t * PI if t < 0.5 else (t - 1.0) * PI)


func _end_flip() -> void:
	face.material = null
	_show_side()
	_dress()


func _show_side() -> void:
	var data: LessonCardData = face.card_resource as LessonCardData
	var shown: PlayingCard = data.playing_card if data != null else null
	if shown == spot.card and (data == null) == (spot.card == null):
		return
	face.card_resource = LessonCardData.new().show_card(spot.card) if spot.card != null else null
	face.queue_redraw()


func _dress() -> void:
	face.dimmed = spot.dimmed
	face.highlighted = spot.lit
	face.tag = spot.tag
	_rise()


func _ring() -> void:
	face.focus_ring = has_focus()
	_rise()


func _hover(inside: bool) -> void:
	_hovered = inside
	_rise()


func _rise() -> void:
	var up: bool = not disabled and not still and (_hovered or has_focus())
	var goal: float = -LIFT if up else 0.0
	if _lift != null:
		_lift.kill()
		_lift = null
	if still or not is_inside_tree():
		face.position.y = goal
	elif face.position.y != goal:
		_lift = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_lift.tween_property(face, "position:y", goal, 0.12)
