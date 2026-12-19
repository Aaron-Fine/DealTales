# SPDX-License-Identifier: MPL-2.0
class_name SuitArt
extends RefCounted
## Project-owned suit symbols, built as polygons. No font glyph is used.
##
## Each suit is a list of simple polygons inside a box from -1 to 1 on both
## axes, y pointing down. [method draw] scales and places them.

const CURVE_STEPS: int = 48
const CIRCLE_STEPS: int = 24

static var _shapes: Dictionary[PlayingCard.Suit, Array] = {}


static func polygons(suit: PlayingCard.Suit) -> Array[PackedVector2Array]:
	if not _shapes.has(suit):
		_shapes[suit] = _build(suit)
	var found: Array[PackedVector2Array] = []
	found.assign(_shapes[suit])
	return found


## Draws a suit centered on [param center]. [param half_size] is half the
## height of the symbol in pixels.
static func draw(
	canvas: CanvasItem, suit: PlayingCard.Suit, center: Vector2, half_size: float, color: Color
) -> void:
	for polygon: PackedVector2Array in polygons(suit):
		var points: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in polygon:
			points.append(center + point * half_size)
		canvas.draw_colored_polygon(points, color)
		points.append(points[0])
		canvas.draw_polyline(points, color, 1.0, true)


static func _build(suit: PlayingCard.Suit) -> Array[PackedVector2Array]:
	match suit:
		PlayingCard.Suit.HEARTS:
			return [_heart(1.0, 1.0, 0.0)]
		PlayingCard.Suit.SPADES:
			return [_heart(0.84, -1.0, -0.24), _stem()]
		PlayingCard.Suit.CLUBS:
			return [
				_circle(Vector2(0.0, -0.52), 0.44),
				_circle(Vector2(-0.52, 0.14), 0.44),
				_circle(Vector2(0.52, 0.14), 0.44),
				_circle(Vector2(0.0, -0.05), 0.3),
				_stem(),
			]
		_:
			return [
				PackedVector2Array(
					[Vector2(0.0, -1.0), Vector2(0.74, 0.0), Vector2(0.0, 1.0), Vector2(-0.74, 0.0)]
				)
			]


## The classic heart curve, scaled to the unit box. [param flip] of -1 turns
## it point-up for the body of a spade.
static func _heart(scale: float, flip: float, shift_y: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(CURVE_STEPS):
		var t: float = TAU * float(index) / float(CURVE_STEPS)
		var x: float = 16.0 * pow(sin(t), 3.0)
		var y: float = -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		# The curve spans about -12 to 17 downward. Center it, then fit to 1.
		var unit: Vector2 = Vector2(x / 16.5, (y - 2.5) / 16.5)
		points.append(Vector2(unit.x * scale, unit.y * scale * flip + shift_y))
	return points


static func _stem() -> PackedVector2Array:
	return PackedVector2Array(
		[
			Vector2(0.0, 0.0),
			Vector2(0.1, 0.55),
			Vector2(0.4, 1.0),
			Vector2(-0.4, 1.0),
			Vector2(-0.1, 0.55),
		]
	)


static func _circle(center: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(CIRCLE_STEPS):
		var angle: float = TAU * float(index) / float(CIRCLE_STEPS)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points
