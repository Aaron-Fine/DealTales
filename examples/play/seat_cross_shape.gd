# SPDX-License-Identifier: MPL-2.0
@tool
class_name SeatCrossShape
extends ContainerShape
## The trick of a full hand: each card lies in front of the seat that played
## it, so the table shows who played what without a label.

const OFFSETS: Dictionary[Hearts.Seat, Vector2] = {
	Hearts.Seat.WILLIAM: Vector2(0.0, -52.0),
	Hearts.Seat.EMILY: Vector2(112.0, 0.0),
	Hearts.Seat.LEARNER: Vector2(0.0, 54.0),
	Hearts.Seat.JAMES: Vector2(-112.0, 0.0),
}

## A hair off straight, as cards land when people play them.
const TURNS: Dictionary[Hearts.Seat, float] = {
	Hearts.Seat.WILLIAM: 0.045,
	Hearts.Seat.EMILY: 0.075,
	Hearts.Seat.LEARNER: -0.03,
	Hearts.Seat.JAMES: -0.075,
}

## The seat of each card in the container, in play order. The board adds a
## seat just before it moves that seat's card in.
var seats: Array[Hearts.Seat] = []


func _compute_raw_cards(cards: Array[Card]) -> ContainerShape.LayoutResult:
	var positions: Array[Vector2] = []
	var rotations: Array[float] = []
	for index: int in range(cards.size()):
		positions.append(OFFSETS[seats[index]] if index < seats.size() else Vector2.ZERO)
		rotations.append(TURNS[seats[index]] if index < seats.size() else 0.0)
	return ContainerShape.LayoutResult.new(positions, rotations)
