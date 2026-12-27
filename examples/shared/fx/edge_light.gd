# SPDX-License-Identifier: MPL-2.0
class_name EdgeLight
extends Node2D
## A short glint along a horizontal edge. The owner supplies local coordinates,
## so this never changes the target's theme, minimum size or input rectangle.

var _edges: Array[Rect2] = []
var _duration: float
var _progress: float = 1.0
var _ink: Color


func _ready() -> void:
	set_process(false)


func flash(edges: Array[Rect2], duration: float, ink: Color = Color.TRANSPARENT) -> void:
	clear()
	if duration <= 0.0:
		return
	_edges.assign(edges)
	_duration = duration
	_ink = ink if ink.a > 0.0 else TableSkin.worn().accent
	_progress = 0.0
	set_process(true)


## True when nothing is drawn and nothing runs.
func is_idle() -> bool:
	return _edges.is_empty() and not is_processing()


func clear() -> void:
	_edges.clear()
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	_progress += delta / _duration
	if _progress >= 1.0:
		clear()
	else:
		queue_redraw()


func _draw() -> void:
	var t: float = smoothstep(0.0, 0.68, _progress)
	var fade: float = 1.0 - smoothstep(0.42, 1.0, _progress)
	for edge: Rect2 in _edges:
		var middle: Vector2 = Vector2(edge.get_center().x, edge.end.y)
		var span: Vector2 = Vector2.RIGHT * edge.size.x * t * 0.5
		draw_line(middle - span, middle + span, Color(_ink, 0.18 * fade), 7.0, true)
		draw_line(middle - span, middle + span, Color(_ink, fade), 2.0, true)
		draw_circle(middle + span, 2.5, Color(TableSkin.worn().text, fade), true, -1, true)
		draw_circle(middle - span, 2.5, Color(TableSkin.worn().text, fade), true, -1, true)
