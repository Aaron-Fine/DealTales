# SPDX-License-Identifier: MPL-2.0
class_name GameTile
extends BaseButton
## One game on the front door: three of its cards, its name, a line about
## it and how the learner has done. The cards lift under the pointer and
## under keyboard focus.

const SIZE: Vector2 = Vector2(272.0, 372.0)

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
	queue_redraw()


func _settle() -> void:
	_goal = 1.0 if has_focus() or is_hovered() else 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _lift == _goal:
		return
	_lift = _goal if _still else move_toward(_lift, _goal, delta * 6.0)
	_place()


## Closed like a hand on the table, fanned a little wider when raised.
func _place() -> void:
	var middle: float = (_faces.size() - 1) * 0.5
	for index: int in range(_faces.size()):
		var turn: float = index - middle
		_faces[index].rotation = deg_to_rad(turn * lerpf(13.0, 19.0, _lift))
		_faces[index].position = Vector2(
			SIZE.x * 0.5 - 48.0, 40.0 - 12.0 * _lift + absf(turn) * 2.0
		)


func _draw() -> void:
	_box.border_color = (
		TableSkin.worn().accent if _goal > 0.0 else Color(TableSkin.worn().panel_border, 0.4)
	)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	if has_focus():
		draw_style_box(_ring, Rect2(Vector2.ZERO, size).grow(5.0))
