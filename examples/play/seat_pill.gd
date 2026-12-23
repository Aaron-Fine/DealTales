# SPDX-License-Identifier: MPL-2.0
class_name SeatPill
extends PanelContainer
## A seat's name and the points it took in this hand, on a dark label
## beside its cards. The seat that plays has a bright edge.

const HEIGHT: float = 32.0

var active: bool = false:
	set(value):
		active = value
		_box.border_color = TableSkin.worn().accent if value else Color(TableSkin.worn().gold, 0.6)
		_box.set_border_width_all(2 if value else 1)
		title.add_theme_color_override(
			"font_color", TableSkin.worn().accent if value else TableSkin.worn().text
		)

var title: Label
var points: Label
var _box: StyleBoxFlat = StyleBoxFlat.new()


func _init(at: Rect2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = at.position
	custom_minimum_size = at.size
	size = at.size
	_box.bg_color = Color(TableSkin.worn().ink_panel, 0.92)
	_box.set_corner_radius_all(roundi(HEIGHT * 0.5))
	_box.content_margin_left = 14.0
	_box.content_margin_right = 14.0
	add_theme_stylebox_override("panel", _box)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	title = ExampleStyle.label("", 16, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points = ExampleStyle.label("", 16, true)
	points.add_theme_color_override("font_color", TableSkin.worn().gold)
	row.add_child(title)
	row.add_child(points)
	active = false
