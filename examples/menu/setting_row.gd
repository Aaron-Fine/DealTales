# SPDX-License-Identifier: MPL-2.0
class_name SettingRow
extends PanelContainer
## One line of a chooser: a label, a description, the chosen value between
## two arrows and a note saying whether it is the default.
##
## The row knows nothing about what it sets. Its owner supplies three
## callables: the value as text, a step by a signed amount and whether the
## value is the default. Left and Right step by one, with Shift or Page Up
## and Page Down by ten. A click on an arrow does the same, so keyboard and
## pointer share one path. A held key repeats.

## The value was stepped. The owner refreshes what depends on it.
signal changed

const BIG_STEP: int = 10
## Space between the row's border and its words, so no text touches it.
const PAD_TOP: int = 5
const PAD_BOTTOM: int = 7
const PAD_LEFT: int = 12
const PAD_RIGHT: int = 8
const ARROW_SIZE: Vector2 = Vector2(30.0, 28.0)

var title: String = ""
var description: String = ""
## Returns the chosen value as text.
var value_text: Callable
## Takes a signed number of steps.
var step: Callable
## Returns true when the chosen value is the default.
var is_default: Callable
## True for a setting with nothing to choose. The arrows are hidden.
var fixed: bool = false
## Width kept for the value between the arrows. The longest option label
## of the shipped catalog fits on one line in it.
var value_width: float = 384.0
## When false the row does not say whether the value is the default.
var show_note: bool = true

var _value: Label
var _note: Label
var _normal: StyleBoxFlat
var _focused: StyleBoxFlat


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	_normal = ExampleStyle.panel_box(1)
	_normal.bg_color = Color(0.05, 0.07, 0.09, 0.6)
	_normal.content_margin_top = PAD_TOP
	_normal.content_margin_bottom = PAD_BOTTOM
	_normal.content_margin_left = PAD_LEFT
	_normal.content_margin_right = PAD_RIGHT
	_normal.border_color = Color(TableSkin.worn().panel_border, 0.35)
	# The margins are measured from the outer edge, so the thicker border
	# of the focused row grows inward and the words stay where they are.
	_focused = _normal.duplicate()
	_focused.border_color = TableSkin.worn().focus
	_focused.set_border_width_all(3)
	add_theme_stylebox_override("panel", _normal)
	focus_entered.connect(add_theme_stylebox_override.bind("panel", _focused))
	focus_exited.connect(add_theme_stylebox_override.bind("panel", _normal))
	accessibility_name = title
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	var heading: Label = ExampleStyle.label(title, 17, true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	row.add_child(_arrow("<", -1))
	_value = ExampleStyle.label("", 15, true)
	_value.custom_minimum_size = Vector2(value_width, ARROW_SIZE.y)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_value.add_theme_constant_override("line_spacing", -3)
	row.add_child(_value)
	row.add_child(_arrow(">", 1))
	_note = ExampleStyle.label("", 15)
	_note.custom_minimum_size = Vector2(56.0, 0.0)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.visible = show_note
	row.add_child(_note)
	var about: Label = ExampleStyle.label(description, 15)
	about.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	about.clip_text = true
	about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(about)
	refresh()


## Reads the value again and redraws the row.
func refresh() -> void:
	if _value == null:
		return
	_value.text = value_text.call()
	var standard: bool = is_default.call()
	_note.text = "only one" if fixed else ("default" if standard else "changed")
	_note.add_theme_color_override(
		"font_color", TableSkin.worn().text_muted if standard or fixed else TableSkin.worn().accent
	)
	accessibility_description = "%s. %s. %s" % [_value.text, _note.text, description]


func shown_value() -> String:
	return _value.text


func note_text() -> String:
	return _note.text


## Steps the value as a key or an arrow would.
func nudge(steps: int) -> void:
	if fixed:
		return
	step.call(steps)
	refresh()
	changed.emit()


func _gui_input(event: InputEvent) -> void:
	var direction: int = 0
	if event.is_action_pressed(&"ui_left", true):
		direction = -1
	elif event.is_action_pressed(&"ui_right", true):
		direction = 1
	var key: InputEventKey = event as InputEventKey
	var big: bool = key != null and key.shift_pressed
	if key != null and key.pressed and key.keycode == KEY_PAGEUP:
		direction = 1
		big = true
	elif key != null and key.pressed and key.keycode == KEY_PAGEDOWN:
		direction = -1
		big = true
	if direction == 0:
		return
	accept_event()
	nudge(direction * (BIG_STEP if big else 1))


func _arrow(text: String, direction: int) -> Button:
	var button: Button = ExampleStyle.button(text, 16)
	button.focus_mode = Control.FOCUS_NONE
	# A small button: the shared style pads for a line of its own.
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box: StyleBoxFlat = button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		box.set_content_margin_all(2)
		button.add_theme_stylebox_override(state, box)
	button.custom_minimum_size = ARROW_SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.visible = not fixed
	button.pressed.connect(_on_arrow_pressed.bind(direction))
	return button


func _on_arrow_pressed(direction: int) -> void:
	grab_focus()
	nudge(direction)
