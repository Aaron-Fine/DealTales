# SPDX-License-Identifier: MPL-2.0
class_name TableSettings
extends Control
## The settings all games share: how much help the table gives, sound,
## motion and speed. The first screen, a game's own page and every table
## open it. The aids change at once. Whoever opened the page takes the
## three switches over on [signal switched].
##
## What belongs to one game, its rules, its length and how much is said, is
## chosen on that game's page.

signal back_requested
## Sound, motion or speed changed here.
signal switched

const TOP: float = 104.0
const ROW: float = 62.0
const LEFT: float = 40.0
const LEFT_WIDTH: float = 660.0
const RIGHT: float = 730.0
const RIGHT_WIDTH: float = 510.0

## Set these before the page enters the tree.
var aids: TableAids = TableAids.new()
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false
## Written on the button that goes back.
var back_text: String = "Back (Esc)"

var _rows: Dictionary[StringName, SettingRow] = {}
var _about: Label
var _back: Button


func _ready() -> void:
	name = "TableSettings"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var felt: ColorRect = ColorRect.new()
	felt.color = TableSkin.worn().felt_dark
	felt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ExampleStyle.dress(felt)
	add_child(felt)
	var title: Label = ExampleStyle.title("Settings", 40)
	title.position = Vector2(LEFT, 14.0)
	add_child(title)
	_text("Help at the table", Vector2(LEFT + 2.0, 72.0), 18, LEFT_WIDTH)
	_text("Sound and motion", Vector2(RIGHT + 2.0, 72.0), 18, RIGHT_WIDTH)
	_build_aids()
	_build_switches()
	var keys: Label = _text(
		"Up and Down choose. Left and Right change a setting. Esc goes back.",
		Vector2(LEFT + 2.0, 684.0),
		15,
		900.0
	)
	keys.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	aids.changed.connect(refresh)
	refresh()
	_rows[&"level"].grab_focus()


## A row by its key: an aid's own, or level, sound, motion and speed.
func row(key: StringName) -> SettingRow:
	return _rows.get(key)


func back_button() -> Button:
	return _back


func about_text() -> String:
	return _about.text


func refresh() -> void:
	for each: SettingRow in _rows.values():
		each.refresh()
	_about.text = TableAids.LEVEL_TEXTS[aids.level()]


func _build_aids() -> void:
	var level: SettingRow = _add(
		&"level", "How much help", "Guided, Standard or Clean sets all the rows below.", 0, LEFT
	)
	level.value_text = func() -> String: return TableAids.LEVEL_NAMES[aids.level()]
	level.is_default = func() -> bool: return aids.level() == TableAids.Level.GUIDED
	level.step = _step_level
	add_child(level)
	for key: StringName in TableAids.keys():
		var made: SettingRow = _add(
			key, TableAids.TITLES[key], TableAids.TEXTS[key], _rows.size(), LEFT
		)
		made.value_text = func() -> String: return "On" if aids.shows(key) else "Off"
		made.is_default = aids.shows.bind(key)
		made.step = func(_steps: int) -> void: aids.switch(key, not aids.shows(key))
		add_child(made)


## Along the three levels. A mix of one's own goes back to an end of them.
func _step_level(steps: int) -> void:
	var all: Array[TableAids.Level] = TableAids.levels()
	var now: int = all.find(aids.level())
	if now < 0:
		aids.use(all[0] if steps > 0 else all[-1])
	else:
		aids.use(all[posmod(now + signi(steps), all.size())])


func _build_switches() -> void:
	var sound: SettingRow = _add(&"sound", "Sound", "M changes it at any time.", 0, RIGHT)
	sound.value_text = func() -> String: return "Off" if muted else "On"
	sound.is_default = func() -> bool: return not muted
	sound.step = func(_steps: int) -> void: _switch(&"sound")
	var motion: SettingRow = _add(&"motion", "Motion", "V changes it at any time.", 1, RIGHT)
	motion.value_text = func() -> String: return "Less" if reduced_motion else "All"
	motion.is_default = func() -> bool: return not reduced_motion
	motion.step = func(_steps: int) -> void: _switch(&"motion")
	var speed: SettingRow = _add(
		&"speed", "Speed", "How fast the others play. F changes it at the table.", 2, RIGHT
	)
	speed.value_text = func() -> String: return "Fast" if fast else "Normal"
	speed.is_default = func() -> bool: return not fast
	speed.step = func(_steps: int) -> void: _switch(&"speed")
	for each: SettingRow in [sound, motion, speed]:
		add_child(each)
	_text("The help you have chosen", Vector2(RIGHT + 2.0, 316.0), 18, RIGHT_WIDTH)
	_about = _text("", Vector2(RIGHT + 2.0, 346.0), 17, RIGHT_WIDTH - 10.0)
	_about.name = "About"
	var elsewhere: Label = _text(
		"Rules, match length and how much is said are chosen for each game on its own page.",
		Vector2(RIGHT + 2.0, 440.0),
		16,
		RIGHT_WIDTH - 10.0
	)
	elsewhere.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_back = ExampleStyle.button(back_text, 18)
	_back.name = "Back"
	_back.position = Vector2(RIGHT, 604.0)
	_back.pressed.connect(back_requested.emit)
	add_child(_back)


func _switch(key: StringName) -> void:
	match key:
		&"sound":
			muted = not muted
		&"motion":
			reduced_motion = not reduced_motion
		&"speed":
			fast = not fast
	_rows[key].refresh()
	switched.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	# Before anything else: going back frees the page.
	get_viewport().set_input_as_handled()
	match key.keycode:
		KEY_ESCAPE, KEY_O:
			back_requested.emit()
		KEY_M:
			_switch(&"sound")
		KEY_V:
			_switch(&"motion")
		KEY_F:
			_switch(&"speed")


## A row in place, for the caller to give its three callables and add.
func _add(key: StringName, title: String, about: String, index: int, column: float) -> SettingRow:
	var made: SettingRow = SettingRow.new()
	made.name = "Row_%s" % key
	made.title = title
	made.description = about
	made.show_note = false
	made.value_width = 150.0
	made.position = Vector2(column, TOP + ROW * index)
	made.custom_minimum_size = Vector2(LEFT_WIDTH if column == LEFT else RIGHT_WIDTH, ROW - 6.0)
	_rows[key] = made
	return made


func _text(words: String, at: Vector2, font_size: int, width: float) -> Label:
	var made: Label = ExampleStyle.label(words, font_size, font_size == 18)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = at
	made.size = Vector2(width, 28.0)
	add_child(made)
	return made
