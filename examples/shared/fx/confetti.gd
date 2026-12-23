# SPDX-License-Identifier: MPL-2.0
class_name Confetti
extends Node2D
## A shower of small suits for a match won. It covers nothing for long,
## takes no input and is gone by itself. A scene with reduced motion does
## not make one.

const PIECES: int = 42
const SECONDS: float = 3.4
const COLORS: Array[Color] = [
	Color("e0bd6a"), Color("ff6b5e"), Color("7cc4ff"), Color("f4f1e6"), Color("6fd08c")
]

var _age: float = 0.0
var _area: Rect2
var _seeds: Array[Vector3] = []


func _init(area: Rect2) -> void:
	name = "Confetti"
	_area = area
	var pick: RandomNumberGenerator = RandomNumberGenerator.new()
	pick.seed = 7
	for index: int in range(PIECES):
		_seeds.append(Vector3(pick.randf(), pick.randf(), pick.randf()))


func _process(delta: float) -> void:
	_age += delta
	if _age > SECONDS:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for index: int in range(_seeds.size()):
		var each: Vector3 = _seeds[index]
		var time: float = _age - each.y * 0.9
		if time <= 0.0:
			continue
		var fall: float = time * (150.0 + each.z * 130.0) + 40.0 * time * time
		if fall > _area.size.y:
			continue
		var at: Vector2 = _area.position + Vector2(each.x * _area.size.x, fall)
		at.x += sin(time * (2.0 + each.z * 2.0) + each.x * TAU) * 18.0
		var fade: float = 1.0 - smoothstep(0.75, 1.0, fall / _area.size.y)
		var suit: PlayingCard.Suit = (index % 4) as PlayingCard.Suit
		# It tumbles: its width goes in and out.
		draw_set_transform(
			at, sin(time * 3.0 + each.y * TAU) * 0.8, Vector2(cos(time * 5.0 + each.z * TAU), 1.0)
		)
		SuitArt.draw(self, suit, Vector2.ZERO, 12.0 + each.z * 9.0, Color(COLORS[index % 5], fade))
