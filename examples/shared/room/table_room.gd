# SPDX-License-Identifier: MPL-2.0
class_name TableRoom
extends Control
## Where the games are played: an evening room with a lamp over a round
## table and the other players behind it. The table's cards and texts are
## drawn over it, and it takes no input.

const WALL: Color = Color("3b2a35")
const FRAME: Color = Color("6d4629")
const NIGHT: Color = Color("24365c")
const MOON: Color = Color("f6e7b0")
const LAMP: Color = Color("d08a3e")
## The cloth of each game, so a glance tells which one is on the table.
const CLOTHS: Dictionary[StringName, Color] = {
	&"hearts": Color("1f6a4b"),
	&"cassino": Color("1f5566"),
	&"cribbage": Color("6a3a2c"),
	&"gin": Color("40386b"),
}

## The middle and the reach of the table top, rail included.
var middle: Vector2 = Vector2(640.0, 551.0)
var reach: Vector2 = Vector2(760.0, 341.0)
var lamp: Vector2 = Vector2(640.0, 400.0)
var window_at: Rect2 = Rect2(396.0, 62.0, 132.0, 118.0)

var _sitters: Dictionary[String, Sitter] = {}
var _wall: ColorRect
var _top: ColorRect
var _fittings: Node2D = Node2D.new()
var _cloth: Color


func _init(game: StringName) -> void:
	name = "Room"
	_cloth = CLOTHS.get(game, ExampleStyle.FELT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wall = _sheet(WALL, preload("res://examples/shared/room/room_wall.gdshader"))
	add_child(_wall)
	_fittings.draw.connect(_draw_fittings)
	add_child(_fittings)
	for who: String in _sitters:
		add_child(_sitters[who])
	_top = _sheet(_cloth, preload("res://examples/shared/room/table_top.gdshader"))
	var felt: ShaderMaterial = _top.material as ShaderMaterial
	felt.set_shader_parameter("middle", middle)
	felt.set_shader_parameter("reach", reach)
	felt.set_shader_parameter("lamp", lamp)
	add_child(_top)


## Somebody behind the table. Call before the room enters the tree.
func seat(who: String, at: Vector2, size_by: float) -> void:
	_sitters[who] = Sitter.new(who, at, size_by)


func set_still(value: bool) -> void:
	for each: Sitter in _sitters.values():
		each.still = value


## Everybody looks at [param point]. [param who] plays, if anybody here does.
func watch(point: Vector2, who: String = "") -> void:
	for each: String in _sitters:
		_sitters[each].watch(point, each == who)


func set_mood(who: String, mood: CharacterArt.Mood) -> void:
	if _sitters.has(who):
		_sitters[who].mood = mood


func mood_of(who: String) -> CharacterArt.Mood:
	return _sitters[who].mood


func calm_down() -> void:
	for each: Sitter in _sitters.values():
		each.mood = CharacterArt.Mood.CALM


func _sheet(color: Color, shader: Shader) -> ColorRect:
	var made: ColorRect = ColorRect.new()
	made.color = color
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = shader
	made.material = look
	return made


func _draw_fittings() -> void:
	var glass: Rect2 = window_at.grow(-9.0)
	_fittings.draw_rect(window_at, FRAME)
	_fittings.draw_rect(glass, NIGHT)
	# The same few stars every evening.
	for star: Vector2 in [
		Vector2(0.12, 0.2),
		Vector2(0.3, 0.12),
		Vector2(0.22, 0.42),
		Vector2(0.42, 0.3),
		Vector2(0.62, 0.62),
		Vector2(0.84, 0.7),
		Vector2(0.14, 0.76),
		Vector2(0.36, 0.86),
		Vector2(0.92, 0.36)
	]:
		_fittings.draw_circle(glass.position + star * glass.size, 1.1, Color(MOON, 0.8))
	var moon: Vector2 = glass.position + glass.size * Vector2(0.74, 0.26)
	_fittings.draw_circle(moon, 13.0, MOON, true, -1.0, true)
	var center: Vector2 = glass.get_center()
	_fittings.draw_rect(Rect2(center.x - 2.5, glass.position.y, 5.0, glass.size.y), FRAME)
	_fittings.draw_rect(Rect2(glass.position.x, center.y - 2.5, glass.size.x, 5.0), FRAME)
