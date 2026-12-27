# SPDX-License-Identifier: MPL-2.0
class_name ScorePad
extends Control
## A sheet of paper on the table with the totals of the match in ink. It is
## there only for a match of more than one hand. The leader's line is
## marked with a small star, so a glance says who is ahead.

const SIZE: Vector2 = Vector2(182.0, 150.0)
const PAPER: Color = Color("fbf5dc")
const RULE: Color = Color(0.56, 0.69, 0.79, 0.7)
const MARGIN: Color = Color(0.79, 0.39, 0.35, 0.7)
const INK: Color = Color("2c4a78")
const FIRST_LINE: float = 52.0
const PITCH: float = 25.0

var _title: String = ""
var _totals: Array[String] = ["", "", "", ""]


func _init() -> void:
	name = "ScorePad"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotation = -0.035


## [param totals] are the lines as written, by seat. The pad is put away
## while [param title] is empty.
func show_totals(title: String, totals: Array[String]) -> void:
	visible = not title.is_empty()
	if title == _title and totals == _totals:
		return
	_title = title
	_totals = totals.duplicate()
	accessibility_name = "Score pad. %s" % text().replace("\n", ". ")
	queue_redraw()


func text() -> String:
	var lines: PackedStringArray = PackedStringArray([_title])
	for seat: Hearts.Seat in Hearts.seats():
		lines.append("%s %s" % [HandText.seat_name(seat), _totals[seat]])
	return "\n".join(lines)


func _draw() -> void:
	var sheet: StyleBoxFlat = StyleBoxFlat.new()
	sheet.bg_color = PAPER
	sheet.set_corner_radius_all(3)
	sheet.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sheet.shadow_size = 7
	sheet.shadow_offset = Vector2(1.0, 4.0)
	draw_style_box(sheet, Rect2(Vector2.ZERO, size))
	var font: Font = TableSkin.worn().dialogue_font
	draw_line(Vector2(26.0, 0.0), Vector2(26.0, size.y), MARGIN, 1.5)
	draw_string(font, Vector2(34.0, 24.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, INK)
	var least: int = 1 << 30
	for total: String in _totals:
		if total.is_valid_int():
			least = mini(least, total.to_int())
	for seat: Hearts.Seat in Hearts.seats():
		var y: float = FIRST_LINE + PITCH * seat
		draw_line(Vector2(0.0, y + 5.0), Vector2(size.x, y + 5.0), RULE, 1.0)
		draw_string(
			font,
			Vector2(34.0, y),
			HandText.seat_name(seat),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			18,
			INK
		)
		draw_string(
			font, Vector2(34.0, y), _totals[seat], HORIZONTAL_ALIGNMENT_RIGHT, 136.0, 18, INK
		)
		if _totals[seat] == str(least):
			_draw_star(Vector2(13.0, y - 6.0))


func _draw_star(at: Vector2) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(10):
		var far: float = 6.5 if index % 2 == 0 else 2.8
		points.append(at + Vector2.from_angle(-PI * 0.5 + PI * 0.2 * index) * far)
	draw_colored_polygon(points, MARGIN.darkened(0.2))
