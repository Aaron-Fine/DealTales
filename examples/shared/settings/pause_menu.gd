# SPDX-License-Identifier: MPL-2.0
class_name PauseMenu
extends Control
## What Esc brings up at a table: go on, settings, rules or leave, so no
## slip of a finger ends a hand. The same panel asks before a deal that was
## begun is dealt again. The table under it stands still meanwhile.
##
## Each choice has a key, and the arrow keys never leave the panel. Esc is
## always the choice that changes nothing.

signal chosen(choice: StringName)

const RESUME: StringName = &"resume"
const SETTINGS: StringName = &"settings"
const RULES: StringName = &"rules"
const LEAVE: StringName = &"leave"
const NOTES: StringName = &"notes"
const HINT: StringName = &"hint"
const AGAIN: StringName = &"again"

const KEYS: Dictionary[Key, StringName] = {
	KEY_ESCAPE: RESUME,
	KEY_O: SETTINGS,
	KEY_H: RULES,
	KEY_N: NOTES,
	KEY_G: HINT,
	KEY_L: LEAVE,
	KEY_R: AGAIN,
}
## Neither closes the panel nor stops at it: the table takes them.
const LET_THROUGH: Array[Key] = [KEY_M, KEY_V]

var _title: String
var _note: String
var _texts: Dictionary[StringName, String] = {}
var _buttons: Dictionary[StringName, Button] = {}


## The pause itself. [param note] says what becomes of the match when the
## learner leaves.
static func for_pause(note: String = "", can_hint: bool = false) -> PauseMenu:
	var made: PauseMenu = PauseMenu.new()
	made._title = "Paused"
	made._note = note
	made._texts = {
		RESUME: "Esc   Resume",
		SETTINGS: "O   Settings",
		RULES: "H   Rules",
		NOTES: "N   Notebook",
	}
	if can_hint:
		made._texts[HINT] = "G   Give me a hint"
	made._texts[LEAVE] = "L   Leave the table"
	return made


## The question before a deal starts over.
static func for_restart() -> PauseMenu:
	var made: PauseMenu = PauseMenu.new()
	made._title = "Deal again?"
	made._note = "You get the same cards and lose what you have played of this deal."
	made._texts = {RESUME: "Esc   Keep playing", AGAIN: "R   Deal again"}
	return made


func _ready() -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil: ColorRect = ColorRect.new()
	veil.color = Color(TableSkin.worn().ink_panel, 0.6)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(middle)
	var panel: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = ExampleStyle.panel_box(2)
	box.bg_color = Color(TableSkin.worn().ink_panel, 0.98)
	box.set_corner_radius_all(18)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", box)
	middle.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.custom_minimum_size = Vector2(360.0, 0.0)
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(ExampleStyle.title(_title, 36))
	for choice: StringName in _texts:
		var made: Button = ExampleStyle.button(_texts[choice], 20)
		made.name = "Pause_%s" % choice
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
		made.pressed.connect(chosen.emit.bind(choice))
		column.add_child(made)
		_buttons[choice] = made
	if not _note.is_empty():
		var note: Label = ExampleStyle.label(_note, 16)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(360.0, 0.0)
		note.add_theme_color_override("font_color", TableSkin.worn().text_muted)
		column.add_child(note)
	_keep_focus_inside()
	_buttons[RESUME].grab_focus()


func button(choice: StringName) -> Button:
	return _buttons.get(choice)


func title_text() -> String:
	return _title


func note_text() -> String:
	return _note


## Up and Down go round. Every other way out leads to the button itself.
func _keep_focus_inside() -> void:
	var all: Array[Button] = _buttons.values()
	for index: int in range(all.size()):
		var each: Button = all[index]
		var before: NodePath = each.get_path_to(all[index - 1])
		var after: NodePath = each.get_path_to(all[(index + 1) % all.size()])
		each.focus_neighbor_top = before
		each.focus_previous = before
		each.focus_neighbor_bottom = after
		each.focus_next = after
		each.focus_neighbor_left = NodePath(".")
		each.focus_neighbor_right = NodePath(".")


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or LET_THROUGH.has(key.keycode):
		return
	# Before anything else: a choice may free this panel and the table.
	get_viewport().set_input_as_handled()
	if key.echo or not KEYS.has(key.keycode):
		return
	var choice: StringName = KEYS[key.keycode]
	if _buttons.has(choice):
		chosen.emit(choice)
