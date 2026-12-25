# SPDX-License-Identifier: MPL-2.0
@tool
class_name FanShape
extends ContainerShape
## A hand of cards held in a gentle arc. The middle of the arc stays at the
## same place whatever the number of cards, so a hand closes up from both
## sides as cards leave it.

var spacing: float
var radius: float
## Turns the whole fan around its middle.
var tilt: float
var _middle: Vector2


## [param middle] is where the top of the arc is, in the container.
func _init(
	card_spacing: float = 60.0,
	arc_radius: float = 4000.0,
	middle: Vector2 = Vector2.ZERO,
	turned: float = 0.0
) -> void:
	spacing = card_spacing
	radius = arc_radius
	_middle = middle
	tilt = turned


func _compute_raw_cards(cards: Array[Card]) -> ContainerShape.LayoutResult:
	var positions: Array[Vector2] = []
	var rotations: Array[float] = []
	var top: Vector2 = Vector2(sin(tilt), -cos(tilt))
	for index: int in range(cards.size()):
		var turn: float = tilt + (index - (cards.size() - 1) * 0.5) * spacing / radius
		positions.append(_middle + (Vector2(sin(turn), -cos(turn)) - top) * radius)
		rotations.append(turn)
	return ContainerShape.LayoutResult.new(positions, rotations)
