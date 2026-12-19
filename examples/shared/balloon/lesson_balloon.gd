# SPDX-License-Identifier: MPL-2.0
class_name LessonBalloon
extends PanelContainer
## A text box for one line: speaker, text, an optional factual footer and a
## hint. It knows nothing about cards, sessions or dialogue files.
##
## Typing and skipping, decided for v0.1: a line appears whole. Nothing types
## out, so there is no "skip" press and one press always means "advance".
## While a line waits, Enter, Space or a left click anywhere advances it
## once. The press is consumed here, so it cannot also activate a card or a
## button. A press that arrives within [member min_read_seconds] of the line
## appearing is swallowed, so a double press or double click cannot skip a
## line nobody saw. A line that does not wait leaves all input alone.
##
## The balloon never takes keyboard focus and ignores the mouse, because
## Simple Cards moves focus on hover.

## The learner pressed advance on a waiting line. Emitted once per line.
signal advance_requested

const CONTINUE_HINT: String = "Enter, Space or click to continue"

## Presses this soon after a line appears are swallowed.
@export var min_read_seconds: float = 0.25

var _speaker: Label
var _text: RichTextLabel
var _footer: Label
var _hint: Label
var _waiting: bool = false
var _shown_seconds: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_theme_stylebox_override("panel", ExampleStyle.panel_box())
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_speaker = ExampleStyle.label("", 21, true)
	_speaker.add_theme_color_override("font_color", ExampleStyle.ACCENT)
	column.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.focus_mode = Control.FOCUS_NONE
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", ExampleStyle.DIALOGUE_FONT)
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_color_override("default_color", ExampleStyle.TEXT)
	column.add_child(_text)
	_footer = ExampleStyle.label("", 18)
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_footer)
	_hint = ExampleStyle.label("", 16)
	_hint.add_theme_color_override("font_color", ExampleStyle.TEXT_MUTED)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)
	hide()


## Shows one line, replacing the one on screen. With [param wait] the
## balloon emits [signal advance_requested] on the next advance press.
func show_text(speaker: String, text: String, footer: String, hint: String, wait: bool) -> void:
	_speaker.text = speaker
	_text.text = text
	_footer.text = footer
	_footer.visible = not footer.is_empty()
	_hint.text = CONTINUE_HINT if wait and hint.is_empty() else hint
	_hint.visible = not _hint.text.is_empty()
	_waiting = wait
	_shown_seconds = 0.0
	show()


func clear() -> void:
	_waiting = false
	hide()


func is_waiting() -> bool:
	return _waiting and visible


func speaker_text() -> String:
	return _speaker.text if visible else ""


func line_text() -> String:
	return _text.text if visible else ""


func footer_text() -> String:
	return _footer.text if visible else ""


func hint_text() -> String:
	return _hint.text if visible else ""


func _process(delta: float) -> void:
	# Scene time, so the guard keeps pace with animations and tree timers.
	if _waiting:
		_shown_seconds += delta


func _input(event: InputEvent) -> void:
	if not is_waiting() or not is_visible_in_tree():
		return
	if not _is_advance_press(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if _shown_seconds < min_read_seconds:
		return
	_waiting = false
	advance_requested.emit()


func _is_advance_press(event: InputEvent) -> bool:
	if event.is_action_pressed(&"ui_accept", true):
		return true
	var click: InputEventMouseButton = event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
