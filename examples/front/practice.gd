# SPDX-License-Identifier: MPL-2.0
@abstract class_name Practice
extends Control
## A page of questions out of one game, one after the other, with no match
## around them. It keeps count of right answers in a row.

signal exit_requested

var best_streak: int = 0
var streak: int = 0
var muted: bool = false
var reduced_motion: bool = false
## Set to ask the same questions every time.
var seed_value: int = 0

var _random: DealRandom
var _sound: TableSound = TableSound.new()
var _fx: TableFx = TableFx.new()
var _streak: Label

## Puts everything on the page.
@abstract func _build() -> void

## Asks the next question.
@abstract func deal() -> void


## A key of the page's own. Returns whether it was one.
func _on_key(_keycode: Key) -> bool:
	return false


func _ready() -> void:
	name = "Practice"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if seed_value <= 0:
		seed_value = randi_range(1, 999999999)
	_random = DealRandom.from_seed(seed_value)
	_random.next_below(2)
	_build()
	_sound.muted = muted
	add_child(_sound)
	add_child(_fx)
	_show_streak()
	deal()


func _score(right: bool) -> void:
	streak = streak + 1 if right else 0
	best_streak = maxi(best_streak, streak)
	_show_streak()


func _show_streak() -> void:
	_streak.text = "%d in a row   ·   best %d" % [streak, best_streak]


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.keycode == KEY_ESCAPE:
		# Before the page goes away, or the key would reach what follows.
		get_viewport().set_input_as_handled()
		exit_requested.emit()
		return
	if key.keycode == KEY_M:
		muted = not muted
		_sound.muted = muted
	elif not _on_key(key.keycode):
		return
	get_viewport().set_input_as_handled()


func _add_title(words: String) -> void:
	var title: Label = ExampleStyle.title(words, 44)
	title.position = Vector2(60.0, 34.0)
	add_child(title)
	_streak = _text("", Vector2(62.0, 100.0), 18, 500.0)
	_streak.add_theme_color_override("font_color", TableSkin.worn().text_muted)


func _add_keys(words: String, at: Vector2 = Vector2(62.0, 684.0), width: float = 900.0) -> void:
	var keys: Label = _text(words, at, 15, width)
	keys.add_theme_color_override("font_color", TableSkin.worn().text_muted)


func _text(words: String, at: Vector2, font_size: int, width: float) -> Label:
	var made: Label = ExampleStyle.label(words, font_size, font_size >= 20)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.position = at
	made.size = Vector2(width, 30.0)
	add_child(made)
	return made
