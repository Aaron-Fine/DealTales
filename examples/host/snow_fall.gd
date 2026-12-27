# SPDX-License-Identifier: MPL-2.0
class_name SnowFall
extends Node2D
## Snow behind a window, drawn from its time alone.

const FLAKES: int = 46
const LEDGE: float = 9.0

## The glass, in the parent's coordinates.
var glass: Rect2
## A moment to stand still at, or a negative number to let it snow. A
## capture that sets it shows the same flakes every time.
var held_at: float = -1.0:
	set(value):
		held_at = value
		if value >= 0.0:
			_time = value
			queue_redraw()

var _time: float = 0.0


func _init(pane: Rect2) -> void:
	glass = pane


func _process(delta: float) -> void:
	if held_at >= 0.0:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	var ink: Color = TableSkin.worn().moon
	for flake: int in range(FLAKES):
		var near: float = 0.5 + 0.5 * (flake % 3)
		var fallen: float = fposmod(flake * 47.3 + _time * (9.0 + 9.0 * near), glass.size.y)
		var aside: float = flake * 61.7 + 7.0 * sin(_time * 0.7 + flake)
		var at: Vector2 = Vector2(fposmod(aside, glass.size.x), fallen)
		draw_circle(glass.position + at, 0.7 + 0.8 * near, Color(ink, 0.85), true, -1.0, true)
	# What has settled on the sill.
	var bank: PackedVector2Array = PackedVector2Array()
	for step: int in range(13):
		var along: float = step / 12.0
		var depth: float = LEDGE + 4.0 * sin(along * 5.0 + 0.6)
		bank.append(Vector2(glass.position.x + along * glass.size.x, glass.end.y - depth))
	bank.append(glass.end)
	bank.append(Vector2(glass.position.x, glass.end.y))
	draw_colored_polygon(bank, ink)
	# The bars stand in front of the weather.
	var frame: Color = TableSkin.worn().window_frame
	var center: Vector2 = glass.get_center()
	draw_rect(Rect2(center.x - 2.5, glass.position.y, 5.0, glass.size.y), frame)
	draw_rect(Rect2(glass.position.x, center.y - 2.5, glass.size.x, 5.0), frame)
