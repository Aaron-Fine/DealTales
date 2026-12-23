# SPDX-License-Identifier: MPL-2.0
class_name CribBoard
extends Control
## The pegging board: a track that winds up and down the panel, two lanes
## side by side, and two pegs a side. The back peg marks where the last
## score began, so a glance shows what it was worth. The learner's pegs are
## square and the other side's round, so neither rests on color.

const STREET: int = 30
const SIDE_COLORS: Array[Color] = [Color("f2b705"), Color("7cc4ff")]

var target: int = 121
var _box: StyleBoxFlat = ExampleStyle.panel_box(1)
var _front: Array[float] = [0.0, 0.0]
var _back: Array[int] = [0, 0]
var _goal: Array[int] = [0, 0]
var _climb: Tween


func _init() -> void:
	name = "Board"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.bg_color = Color("6b4a2e")
	_box.border_color = Color("3c2817")
	_box.set_border_width_all(3)


## Moves the pegs. A side whose score did not change keeps both of its
## pegs where they are.
func show_scores(scores: Array[int], seconds: float) -> void:
	if scores == _goal:
		return
	if _climb != null:
		_climb.kill()
		_climb = null
	for side: int in range(2):
		_front[side] = float(_goal[side])
		if scores[side] < _goal[side]:
			# Dealt again: the pegs go back to where they stood.
			_front[side] = float(scores[side])
			_back[side] = scores[side]
		elif scores[side] > _goal[side]:
			_back[side] = _goal[side]
		_goal[side] = scores[side]
	if seconds <= 0.0:
		_front = [float(_goal[0]), float(_goal[1])]
		queue_redraw()
		return
	_climb = create_tween().set_parallel()
	for side: int in range(2):
		_climb.tween_method(_put.bind(side), _front[side], float(_goal[side]), seconds)


## Front and back peg of a side.
func pegs(side: Duel.Seat) -> Array[int]:
	return [_goal[side], _back[side]]


func _put(value: float, side: int) -> void:
	_front[side] = value
	queue_redraw()


## The middle of a hole. Hole 0 lies before the first street, the last one
## stands alone at the end.
func hole(number: float, lane: int) -> Vector2:
	var streets: int = maxi(1, floori((target - 1) / float(STREET)))
	var width: float = (size.x - 40.0) / streets
	var at: float = clampf(number, 0.0, float(target))
	var street: int = clampi(floori((at - 1.0) / STREET), 0, streets - 1)
	var along: float = at - 1.0 - street * STREET
	var step: float = (size.y - 92.0) / (STREET - 1 + 5)
	# A gap after every five holes, as on a real board.
	var offset: float = along + clampf(floorf(along / 5.0), -1.0, 5.0)
	var bottom: float = size.y - 40.0
	var y: float = bottom - offset * step
	if street % 2 == 1:
		y = bottom - (STREET - 1 + 5) * step + offset * step
	var x: float = 20.0 + width * (street + 0.5) + (-9.0 if lane == 0 else 9.0)
	return Vector2(x, y)


func _draw() -> void:
	draw_style_box(_box, Rect2(Vector2.ZERO, size))
	for lane: int in range(2):
		for number: int in range(target + 1):
			var at: Vector2 = hole(number, lane)
			draw_circle(at, 2.6, Color("2a1b10"), true, -1.0, true)
	var streets: int = maxi(1, floori((target - 1) / float(STREET)))
	var font: Font = ExampleStyle.INTERFACE_FONT
	for street: int in range(streets):
		var last: Vector2 = hole((street + 1) * STREET, 0)
		var lift: float = -14.0 if street % 2 == 0 else 24.0
		draw_string(
			font,
			last + Vector2(-11.0, lift),
			str((street + 1) * STREET),
			HORIZONTAL_ALIGNMENT_CENTER,
			40.0,
			14,
			ExampleStyle.TEXT
		)
	for side: int in range(2):
		_draw_peg(hole(_back[side], side), side, 0.55)
		_draw_peg(hole(_front[side], side), side, 1.0)


func _draw_peg(at: Vector2, side: int, strength: float) -> void:
	var ink: Color = Color(SIDE_COLORS[side], strength)
	if side == Duel.Seat.LEARNER:
		draw_rect(Rect2(at - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(at - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), ink)
	else:
		draw_circle(at, 7.5, Color(0, 0, 0, 0.6), true, -1.0, true)
		draw_circle(at, 5.5, ink, true, -1.0, true)
