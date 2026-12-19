# SPDX-License-Identifier: MPL-2.0
class_name RainWindow
extends Node2D
## A view over the rooftops. Coordinates are relative to the arch centre.

const FRAME: Color = Color("211c2a")
const BRASS: Color = Color("c6a777")
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 133, FRAME, true, -1, true)
	draw_circle(Vector2.ZERO, 120, Color("666383"), true, -1, true)
	draw_rect(Rect2(-133, 0, 266, 244), FRAME)
	for row: int in range(119):
		var sky: Color = Color("666383").lerp(Color("e3ac92"), smoothstep(0, 94, row))
		draw_rect(Rect2(-120, row * 2, 240, 2), sky)
	draw_circle(Vector2(58, 44), 24, Color("ffdfaa"), true, -1, true)
	for layer: int in range(2):
		var ink: Color = Color("645775") if layer == 0 else Color("38354f")
		for index: int in range(6):
			var x: float = -120 + index * 40
			var y: float = 113 + layer * 48 + (index * 31 + layer * 13) % 39
			draw_rect(Rect2(x, y, 40, 238 - y), ink)
			draw_colored_polygon(
				PackedVector2Array([Vector2(x, y), Vector2(x + 20, y - 24), Vector2(x + 40, y)]),
				ink
			)
			draw_rect(Rect2(x + 6, y - 22, 6, 22), ink)
			if (index + layer) % 3 != 0:
				draw_rect(Rect2(x + 13, y + 8, 5, 11), Color("edbd83"))
				draw_rect(Rect2(x + 20, y + 8, 5, 11), Color("ffda93"))
	for drop: int in range(105):
		var y: float = fposmod(drop * 61.7 + _time * (42 + drop % 5 * 10), 342) - 119
		var point: Vector2 = Vector2(fposmod(drop * 37.1 - y * 0.22, 230) - 113, y)
		if y >= 0 or point.length() < 117:
			draw_line(point, point + Vector2(-2, 10), Color(0.85, 0.91, 1.0, 0.29), 1.3, true)
	draw_line(Vector2(0, -120), Vector2(0, 238), FRAME, 8)
	draw_line(Vector2(-120, 0), Vector2(120, 0), FRAME, 8)
	draw_arc(Vector2.ZERO, 128, PI, TAU, 64, BRASS, 2, true)
	for side: int in [-1, 1]:
		draw_line(Vector2(side * 128, 0), Vector2(side * 128, 244), BRASS, 2, true)
	draw_rect(Rect2(-148, 240, 296, 12), FRAME)
	draw_rect(Rect2(-148, 240, 296, 2), BRASS)
	SuitArt.draw(self, PlayingCard.Suit.CLUBS, Vector2.ZERO, 16, BRASS)
