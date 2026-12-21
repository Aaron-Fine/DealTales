# SPDX-License-Identifier: MPL-2.0
class_name RainWindow
extends Node2D
## A view over the rooftops. Coordinates are relative to the arch centre.
##
## Three layers, back to front: the sky and roofs, the rain, the window
## frame. Only the rain changes, so only the rain is redrawn each frame.

const FRAME: Color = Color("211c2a")
const BRASS: Color = Color("c6a777")

## A moment for the rain to stand still at, in seconds of its fall, or a
## negative number to let it fall. The rain is drawn from its time alone,
## so a capture that sets this shows the same drops in the same places
## every time, on any machine and at any frame rate.
var held_at: float = -1.0:
	set(value):
		held_at = value
		if value >= 0.0:
			_rain.time = value
			_rain.queue_redraw()

var _rain: Rain = Rain.new()
var _bars: Bars = Bars.new()


func _ready() -> void:
	add_child(_rain)
	add_child(_bars)


func _process(delta: float) -> void:
	if held_at >= 0.0:
		return
	_rain.time += delta
	_rain.queue_redraw()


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


## The falling drops, the only layer that moves.
class Rain:
	extends Node2D

	const DROP: Color = Color(0.85, 0.91, 1.0, 0.29)
	const STREAK: Vector2 = Vector2(-2, 10)

	var time: float = 0.0

	func _draw() -> void:
		for drop: int in range(105):
			var y: float = fposmod(drop * 61.7 + time * (42 + drop % 5 * 10), 342) - 119
			var point: Vector2 = Vector2(fposmod(drop * 37.1 - y * 0.22, 230) - 113, y)
			if y >= 0 or point.length() < 117:
				draw_line(point, point + STREAK, DROP, 1.3, true)
		# Water clings to the near pane, then runs down in short spurts.
		for bead: int in range(12):
			var phase: float = fposmod(time * 0.16 + bead * 0.37, 1.0)
			var x: float = (bead * 83) % 210 - 105
			var y: float = 12 + (bead * 47) % 92 + 116 * smoothstep(0.28, 1.0, phase)
			var p: Vector2 = Vector2(x, y)
			var ink: Color = Color(DROP, 0.48 * sin(PI * phase))
			draw_line(p, p + Vector2.UP * 15, Color(ink, ink.a * 0.32), 1.6, true)
			draw_circle(p, 1.7, ink, true, -1, true)


## The glazing bars, the brass trim and the sill, in front of the rain.
class Bars:
	extends Node2D

	func _draw() -> void:
		draw_line(Vector2(0, -120), Vector2(0, 238), FRAME, 8)
		draw_line(Vector2(-120, 0), Vector2(120, 0), FRAME, 8)
		draw_arc(Vector2.ZERO, 128, PI, TAU, 64, BRASS, 2, true)
		for side: int in [-1, 1]:
			draw_line(Vector2(side * 128, 0), Vector2(side * 128, 244), BRASS, 2, true)
		draw_rect(Rect2(-148, 240, 296, 12), FRAME)
		draw_rect(Rect2(-148, 240, 296, 2), BRASS)
		SuitArt.draw(self, PlayingCard.Suit.CLUBS, Vector2.ZERO, 16, BRASS)
