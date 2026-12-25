# SPDX-License-Identifier: MPL-2.0
class_name MeldMarks
extends Control
## Brackets under groups of cards with a word each: "run", "set" or what
## the loose cards cost.


class Mark:
	extends RefCounted
	var from: float
	var to: float
	var top: float
	var text: String
	var is_meld: bool


var _marks: Array[Mark] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func clear() -> void:
	_marks.clear()
	queue_redraw()


func add(from: float, to: float, top: float, text: String, is_meld: bool) -> void:
	var mark: Mark = Mark.new()
	mark.from = from
	mark.to = to
	mark.top = top
	mark.text = text
	mark.is_meld = is_meld
	_marks.append(mark)
	queue_redraw()


## Moves every mark at one height by [param shift].
func shift_row(top: float, shift: Vector2) -> void:
	for mark: Mark in _marks:
		if is_equal_approx(mark.top, top):
			mark.from += shift.x
			mark.to += shift.x
			mark.top += shift.y
	queue_redraw()


func texts() -> Array[String]:
	var found: Array[String] = []
	for mark: Mark in _marks:
		found.append(mark.text)
	return found


func _draw() -> void:
	for mark: Mark in _marks:
		var ink: Color = TableSkin.worn().accent if mark.is_meld else TableSkin.worn().text_muted
		var width: float = 3.0 if mark.is_meld else 1.5
		var font: Font = TableSkin.worn().interface_bold_font
		var words: float = font.get_string_size(mark.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var middle: float = (mark.from + mark.to) * 0.5
		var y: float = mark.top + 8.0
		if mark.to - mark.from > words + 20.0:
			draw_line(Vector2(mark.from, y), Vector2(middle - words * 0.5 - 7.0, y), ink, width)
			draw_line(Vector2(middle + words * 0.5 + 7.0, y), Vector2(mark.to, y), ink, width)
		draw_string(
			font,
			Vector2(middle - words * 0.5, mark.top + 13.0),
			mark.text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			ink
		)
