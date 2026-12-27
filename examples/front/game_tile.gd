# SPDX-License-Identifier: MPL-2.0
class_name GameTile
extends BaseButton
## One game on the front door: three of its cards, its name, a line about
## it and how the learner has done. The cards lift under the pointer and
## under keyboard focus.

const SIZE: Vector2 = Vector2(272.0, 372.0)

var cloth: Color = TableSkin.worn().felt
var _box: StyleBoxFlat = ExampleStyle.panel_box(2)
var _ring: StyleBoxFlat = StyleBoxFlat.new()
var _faces: Array[LessonCardFace] = []
var _about: Label
var _record: Label
var _lift: float = 0.0
var _goal: float = 0.0
var _still: bool = false


func _init(title: String, about: String, cards: Array[String]) -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = title
	accessibility_description = about
	_box.bg_color = Color(TableSkin.worn().ink_panel, 0.97)
	_box.set_corner_radius_all(16)
	_box.shadow_size = 9
	_box.shadow_offset = Vector2(0, 5)
	_box.shadow_color = Color(TableSkin.worn().panel, 0.52)
	_ring.draw_center = false
	_ring.set_corner_radius_all(20)
	_ring.set_border_width_all(4)
	_ring.border_color = TableSkin.worn().focus
	for index: int in range(cards.size()):
		var face: LessonCardFace = CardPicture.make(
			PlayingCard.from_id(StringName(cards[index])), 1.0
		)
		face.pivot_offset = Vector2(48.0, 190.0)
		add_child(face)
		_faces.append(face)
	var name_label: Label = _line(title, 30, true, 214.0)
	name_label.add_theme_font_override("font", TableSkin.worn().dialogue_font)
	name_label.add_theme_color_override("font_color", TableSkin.worn().title)
	_about = _line(about, 17, false, 258.0)
	_about.size = Vector2(SIZE.x - 40.0, 60.0)
	_record = _line("", 15, false, 340.0)
	_record.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	for changed: Signal in [focus_entered, mouse_entered]:
		changed.connect(_raise.bind(1.0))
	focus_exited.connect(_settle)
	mouse_exited.connect(_settle)
	_place()


func set_record(text: String) -> void:
	_record.text = text


func record_text() -> String:
	return _record.text


## True to move the cards at once and not over time.
func set_still(value: bool) -> void:
	_still = value
	if value:
		_lift = _goal
		_place()


func _line(text: String, font_size: int, bold: bool, top: float) -> Label:
	var made: Label = ExampleStyle.label(text, font_size, bold)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = Vector2(20.0, top)
	made.size = Vector2(SIZE.x - 40.0, 30.0)
	made.custom_minimum_size = Vector2(SIZE.x - 40.0, 0.0)
	add_child(made)
	return made


func _raise(amount: float) -> void:
	_goal = amount
	if _still:
		_lift = _goal
		_place()
	queue_redraw()


func _settle() -> void:
	_raise(1.0 if has_focus() or is_hovered() else 0.0)


func _process(delta: float) -> void:
	if _lift == _goal:
		return
	_lift = _goal if _still else move_toward(_lift, _goal, delta * 3.8)
	_place()


## Closed like a hand on the table, fanned a little wider when raised.
func _place() -> void:
	var middle: float = (_faces.size() - 1) * 0.5
	for index: int in range(_faces.size()):
		var turn: float = index - middle
		_faces[index].rotation = deg_to_rad(turn * lerpf(14.0, 21.0, _lift))
		_faces[index].position = Vector2(
			SIZE.x * 0.5 - 48.0 + turn * _lift * 6.0, 42.0 - 11.0 * _lift + absf(turn) * 2.0
		)
	queue_redraw()


func _draw() -> void:
	_box.border_color = (
		TableSkin.worn().accent if _goal > 0.0 else Color(TableSkin.worn().panel_border, 0.4)
	)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	_draw_medallion()
	if has_focus():
		draw_style_box(_ring, Rect2(Vector2.ZERO, size).grow(5.0))


## A gilt dial in the cloth of this game. All motion follows the card fan
## so a resting menu does not redraw, and hit regions never move.
func _draw_medallion() -> void:
	var skin: TableSkin = TableSkin.worn()
	var center: Vector2 = Vector2(136, 108)
	var radius: float = 95.0 + _lift * 4.0
	var brass: Color = Color(skin.gold, 0.48 + 0.42 * _lift)
	for layer: int in range(8):
		draw_circle(
			center, radius - layer * 8.0, Color(cloth, 0.64 if layer == 0 else 0.22), true, -1, true
		)
	for inset: float in [0.0, 6.0]:
		draw_arc(center, radius - inset, 0, TAU, 96, brass, 1.5, true)
	for index: int in range(48):
		var ray: Vector2 = Vector2.UP.rotated(TAU * index / 48.0 + _lift * 0.13)
		var reach: float = 20.0 if index % 4 == 0 else 13.0
		draw_line(center + ray * (radius - reach), center + ray * (radius - 7.0), brass, 1.5, true)
	for side: float in [-1.0, 1.0]:
		var x: float = center.x + side * 111.0
		var sparkle: float = sin(PI * _lift) * 6.0
		for step: int in range(-1, 2):
			var at: Vector2 = Vector2(x, center.y + step * 21.0)
			var half: float = 7.0 + sparkle if step == 0 else 3.0
			SuitArt.draw(self, PlayingCard.Suit.DIAMONDS, at, half, brass)
		draw_line(Vector2(x, 205), Vector2(x - side * 67, 205), brass, 1.0, true)
