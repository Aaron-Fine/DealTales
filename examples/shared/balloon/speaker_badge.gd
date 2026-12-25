# SPDX-License-Identifier: MPL-2.0
class_name SpeakerBadge
extends Control
## The small mark beside a speaker's name: one filled shape in the
## speaker's colour. See [SpeakerStyle].

var arrival: Vector2:
	set(value):
		arrival = value
		queue_redraw()

var shape: SpeakerStyle.Shape = SpeakerStyle.Shape.NONE:
	set(value):
		shape = value
		visible = value != SpeakerStyle.Shape.NONE
		queue_redraw()

var color: Color = TableSkin.worn().accent:
	set(value):
		color = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(16.0, 16.0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _draw() -> void:
	var box: Rect2 = Rect2(arrival, size).grow(-1.0)
	var middle: Vector2 = box.get_center()
	match shape:
		SpeakerStyle.Shape.SQUARE:
			draw_rect(box.grow(-1.0), color)
		SpeakerStyle.Shape.CIRCLE:
			draw_circle(middle, box.size.x / 2.0, color, true, -1.0, true)
		SpeakerStyle.Shape.DIAMOND:
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(middle.x, box.position.y - 1.0),
						Vector2(box.end.x + 1.0, middle.y),
						Vector2(middle.x, box.end.y + 1.0),
						Vector2(box.position.x - 1.0, middle.y),
					]
				),
				color
			)
		SpeakerStyle.Shape.TRIANGLE:
			draw_colored_polygon(
				PackedVector2Array(
					[
						Vector2(middle.x, box.position.y),
						Vector2(box.end.x + 1.0, box.end.y),
						Vector2(box.position.x - 1.0, box.end.y),
					]
				),
				color
			)
