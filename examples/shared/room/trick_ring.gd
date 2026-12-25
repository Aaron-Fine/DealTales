# SPDX-License-Identifier: MPL-2.0
class_name TrickRing
extends Node2D
## A fine line around the trick, with a gold stretch before the seat whose
## card is highest so far. It says who is winning without another word.

const REACH: Vector2 = Vector2(204.0, 116.0)
const HALF_STRETCH: float = 0.5
## Where each seat sits around the ring, as an angle on the screen.
const ANGLES: Dictionary[Hearts.Seat, float] = {
	Hearts.Seat.WILLIAM: -PI * 0.5,
	Hearts.Seat.EMILY: 0.0,
	Hearts.Seat.LEARNER: PI * 0.5,
	Hearts.Seat.JAMES: PI,
}

## The [enum Hearts.Seat] marked, or -1.
var winning: int = -1:
	set(value):
		if winning != value:
			winning = value
			queue_redraw()


func _draw() -> void:
	draw_polyline(_stretch(0.0, TAU, 72), Color(TableSkin.worn().gold, 0.34), 2.0, true)
	if winning < 0:
		return
	var seat: Hearts.Seat = winning as Hearts.Seat
	# Seen from the side, the ends of the ring are steeper: they get less.
	var half: float = HALF_STRETCH if absf(sin(ANGLES[seat])) > 0.5 else HALF_STRETCH * 1.3
	draw_polyline(
		_stretch(ANGLES[seat] - half, ANGLES[seat] + half, 24), TableSkin.worn().gold, 6.0, true
	)


func _stretch(from: float, to: float, steps: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(steps + 1):
		points.append(Vector2.from_angle(lerpf(from, to, float(index) / steps)) * REACH)
	return points
