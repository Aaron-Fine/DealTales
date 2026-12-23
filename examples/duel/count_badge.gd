# SPDX-License-Identifier: MPL-2.0
class_name CountBadge
extends Control
## A number in a ring with a word under it: the count in the play, a hand
## as it is counted. It swells for a moment when the number changes.

const RADIUS: float = 38.0

var _number: int = 0
var _word: String = ""
var _swell: float = 0.0
var _limit: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(RADIUS, RADIUS) * 2.0
	set_process(false)


## [param limit] fills the ring as the number nears it. 0 leaves it plain.
func show_number(number: int, word: String, limit: int = 0) -> void:
	if number != _number and visible:
		_swell = 1.0
		set_process(true)
	_number = number
	_word = word
	_limit = limit
	show()
	queue_redraw()


func text() -> String:
	return "%d %s" % [_number, _word] if visible else ""


func _process(delta: float) -> void:
	_swell = maxf(0.0, _swell - delta * 4.0)
	if _swell <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var middle: Vector2 = Vector2(RADIUS, RADIUS)
	var font: Font = TableSkin.worn().interface_bold_font
	draw_circle(middle, RADIUS, TableSkin.worn().panel, true, -1.0, true)
	draw_arc(middle, RADIUS, 0.0, TAU, 48, Color(TableSkin.worn().panel_border, 0.35), 3.0, true)
	if _limit > 0 and _number > 0:
		var share: float = minf(1.0, _number / float(_limit))
		var from: float = -PI * 0.5
		draw_arc(middle, RADIUS, from, from + TAU * share, 48, TableSkin.worn().accent, 5.0, true)
	var letters: int = 34 + roundi(8.0 * _swell)
	draw_string(
		font,
		Vector2(0.0, RADIUS + letters * 0.36),
		str(_number),
		HORIZONTAL_ALIGNMENT_CENTER,
		RADIUS * 2.0,
		letters,
		TableSkin.worn().text
	)
	draw_string(
		TableSkin.worn().interface_font,
		Vector2(-30.0, RADIUS * 2.0 + 20.0),
		_word,
		HORIZONTAL_ALIGNMENT_CENTER,
		RADIUS * 2.0 + 60.0,
		15,
		TableSkin.worn().text_muted
	)
