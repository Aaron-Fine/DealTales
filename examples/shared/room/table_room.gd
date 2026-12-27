# SPDX-License-Identifier: MPL-2.0
class_name TableRoom
extends Control
## Where the games are played: an evening room with a lamp over a round
## table and the other players behind it. The table's cards and texts are
## drawn over it, and it takes no input.

## The middle and the reach of the table top, rail included.
var middle: Vector2 = Vector2(640.0, 551.0)
var reach: Vector2 = Vector2(760.0, 341.0)
var lamp: Vector2 = Vector2(640.0, 400.0)
var window_at: Rect2 = Rect2(396.0, 62.0, 132.0, 118.0)

## Brass portrait arches on the game selection screen.
var welcome: bool = false

var _sitters: Dictionary[String, Sitter] = {}
var _top: ColorRect
var _fittings: Node2D = Node2D.new()
var _cloth: Color


func _init(game: StringName) -> void:
	name = "Room"
	_cloth = TableSkin.worn().cloths.get(game, TableSkin.worn().felt)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin: TableSkin = TableSkin.worn()
	if skin.backdrop != null:
		add_child(_picture(skin.backdrop))
		var shade: ColorRect = ColorRect.new()
		shade.color = skin.backdrop_shade
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)
	elif not skin.open_room:
		add_child(_sheet(skin.wall, preload("res://examples/shared/room/room_wall.gdshader")))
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


func _picture(backdrop: Texture2D) -> TextureRect:
	var made: TextureRect = TextureRect.new()
	made.name = "Backdrop"
	made.texture = backdrop
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func _draw_fittings() -> void:
	var skin: TableSkin = TableSkin.worn()
	if welcome:
		for person: Sitter in _sitters.values():
			_arch(person.position, skin)
	var glass: Rect2 = window_at.grow(-9.0)
	_fittings.draw_rect(window_at, skin.window_frame)
	_fittings.draw_rect(glass, skin.night)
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
		_fittings.draw_circle(glass.position + star * glass.size, 1.1, Color(skin.moon, 0.8))
	var moon: Vector2 = glass.position + glass.size * Vector2(0.74, 0.26)
	_fittings.draw_circle(moon, 13.0, skin.moon, true, -1.0, true)
	var center: Vector2 = glass.get_center()
	_fittings.draw_rect(
		Rect2(center.x - 2.5, glass.position.y, 5.0, glass.size.y), skin.window_frame
	)
	_fittings.draw_rect(
		Rect2(glass.position.x, center.y - 2.5, glass.size.x, 5.0), skin.window_frame
	)


func _arch(at: Vector2, skin: TableSkin) -> void:
	var top: Vector2 = at + Vector2.DOWN * 10.0
	var brass: Color = Color(skin.gold, 0.75)
	var shade: Color = skin.wall.lerp(skin.night, 0.68)
	_fittings.draw_circle(top, 60.0, shade, true, -1, true)
	_fittings.draw_rect(Rect2(top + Vector2(-60, 0), Vector2(120, 104)), shade)
	for radius: float in [55.0, 60.0]:
		_fittings.draw_arc(top, radius, PI, TAU, 48, brass, 1.6, true)
		for side: float in [-1.0, 1.0]:
			var end: Vector2 = top + Vector2(side * radius, 0)
			_fittings.draw_line(end, end + Vector2.DOWN * 104, brass, 1.6, true)
	for index: int in range(-3, 4):
		var ray: Vector2 = Vector2.UP.rotated(index * 0.38)
		var length: float = 7.0 if index == 0 else 3.0
		SuitArt.draw(_fittings, PlayingCard.Suit.DIAMONDS, top + ray * 60, length, skin.title)
