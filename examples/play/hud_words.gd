# SPDX-License-Identifier: MPL-2.0
class_name HudWords
extends RefCounted
## Where the words of a [HandHud] are on screen: the room the text takes,
## not the boxes of its labels, which are wider. For whatever is drawn
## beside the words or must keep off them. It reads and changes nothing.

## The space between the facts and a mark drawn beside them.
const FACT_MARK_GAP: float = 14.0

var _facts: Label
var _points: Dictionary[Hearts.Seat, Label]


func _init(facts: Label, points: Dictionary[Hearts.Seat, Label]) -> void:
	_facts = facts
	_points = points


## The room the facts at the top right take.
func facts_box() -> Rect2:
	return box(_facts, 0, _facts.text.count("\n") + 1)


## The room the line "Hearts are broken" (or "not broken yet") takes.
func hearts_fact_box() -> Rect2:
	var lines: PackedStringArray = _facts.text.split("\n")
	for index: int in range(lines.size()):
		if lines[index].begins_with("Hearts"):
			return box(_facts, index, 1)
	return facts_box()


## Where a mark of the given half-height belongs when hearts break: left
## of the facts, level with the line that says so, clear of every word.
func hearts_fact_point(reach: float) -> Vector2:
	var room: Rect2 = TableFx.heart_box(Vector2.ZERO, reach)
	var x: float = (
		facts_box().position.x
		- (FACT_MARK_GAP + room.end.x) * _facts.get_global_transform().x.length()
	)
	return Vector2(x, hearts_fact_box().get_center().y)


## The room the words under a seat's name take: its points and, at a
## concealed table, its count of cards.
func plate_points_box(seat: Hearts.Seat) -> Rect2:
	return box(_points[seat], 0, _points[seat].text.count("\n") + 1)


## The room [param count] lines of a label take from line [param first],
## by the label's own font, spacing and alignment. Lines are not wrapped.
static func box(label: Label, first: int, count: int) -> Rect2:
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var pitch: float = label.get_line_height() + label.get_theme_constant("line_spacing")
	var lines: PackedStringArray = label.text.split("\n")
	var width: float = 0.0
	for index: int in range(first, mini(first + count, lines.size())):
		var line_width: float = (
			font.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		)
		width = maxf(width, line_width)
	var left: float = 0.0
	if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		left = label.size.x - width
	elif label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		left = (label.size.x - width) * 0.5
	return (
		label.get_global_transform()
		* Rect2(Vector2(left, first * pitch), Vector2(width, count * pitch))
	)
