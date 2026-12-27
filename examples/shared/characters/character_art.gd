# SPDX-License-Identifier: MPL-2.0
class_name CharacterArt
extends RefCounted
## William, Emily and James, drawn from simple shapes around a middle at
## the origin. A [Portrait] shows them in a round frame and a [Sitter]
## across the table.
##
## A face changes only with what everybody at the table saw: who plays now
## and who just took something. It never tells what a character holds.

enum Mood { CALM = 0, PLEASED = 1, RUEFUL = 2 }

const LINE: Color = Color("20232b")
## The round frame of a portrait, seen from its middle.
const FRAME: float = 29.5


## Whether there is a face for this speaker. A host's own speakers and the
## table have none.
static func has_face(who: String) -> bool:
	return TableSkin.character(who) != null


## Head and shoulders. [param framed] cuts the shoulders to the round frame
## of a portrait. [param gaze] moves the eyes, from -1 to 1 each way.
static func draw(
	canvas: CanvasItem, named: String, mood: Mood, gaze: Vector2, framed: bool
) -> void:
	var look: CharacterSkin = TableSkin.character(named)
	if look == null:
		return
	var picture: Texture2D = look.face_for(mood) if framed else look.figure_for(mood)
	if picture != null:
		_draw_picture(canvas, picture, look, framed)
		return
	var who: String = CastNames.USUAL[StringName(look.key)]
	var skin: Color = look.skin
	var hair: Color = look.hair
	if who == "Emily":
		canvas.draw_circle(Vector2(0.0, -3.0), 17.5, hair, true, -1.0, true)
		canvas.draw_colored_polygon(_rounded(Rect2(-17.5, -4.0, 35.0, 21.0), 6.0), hair)
	elif who == "James":
		canvas.draw_circle(Vector2(0.0, -9.0), 15.5, hair, true, -1.0, true)
	var shirt: Color = look.color.darkened(0.08)
	canvas.draw_colored_polygon(_framed_shoulders() if framed else _shoulders(), shirt)
	canvas.draw_colored_polygon(
		PackedVector2Array([Vector2(-6.5, 10.0), Vector2(6.5, 10.0), Vector2(0.0, 18.0)]),
		skin.darkened(0.12)
	)
	canvas.draw_rect(Rect2(-4.5, 5.0, 9.0, 7.0), skin.darkened(0.12))
	canvas.draw_circle(Vector2(0.0, -4.0), 13.0, skin, true, -1.0, true)
	_draw_hair(canvas, who, hair)
	_draw_features(canvas, who, hair.darkened(0.35), mood, gaze)


## A host's own picture: the upper square of it in the round frame, or all
## of it behind the table.
static func _draw_picture(
	canvas: CanvasItem, picture: Texture2D, look: CharacterSkin, framed: bool
) -> void:
	var full: Vector2 = picture.get_size()
	if not framed:
		var tall: Vector2 = full * look.figure_height / full.y
		var corner: Vector2 = Vector2(-tall.x * 0.5, look.figure_bottom - tall.y)
		canvas.draw_texture_rect(picture, Rect2(corner, tall), false)
		return
	var side: float = minf(full.x, full.y)
	var points: PackedVector2Array = PackedVector2Array()
	var places: PackedVector2Array = PackedVector2Array()
	for index: int in range(48):
		var toward: Vector2 = Vector2.from_angle(TAU * index / 48.0)
		points.append(toward * FRAME)
		var pixel: Vector2 = (
			Vector2((full.x - side) * 0.5, 0.0) + (toward + Vector2.ONE) * side * 0.5
		)
		places.append(pixel / full)
	canvas.draw_colored_polygon(points, Color.WHITE, places, picture)


static func _draw_hair(canvas: CanvasItem, who: String, hair: Color) -> void:
	match who:
		"William":
			canvas.draw_colored_polygon(_cap(Vector2(0.0, -7.0), 14.0, 0.0), hair)
			canvas.draw_circle(Vector2(-13.0, -5.0), 3.6, hair, true, -1.0, true)
			canvas.draw_circle(Vector2(13.0, -5.0), 3.6, hair, true, -1.0, true)
		"Emily":
			canvas.draw_colored_polygon(_cap(Vector2(0.0, -6.0), 14.0, 0.35), hair)
		_:
			canvas.draw_colored_polygon(_cap(Vector2(0.0, -8.0), 13.5, 0.0), hair)


static func _draw_features(
	canvas: CanvasItem, who: String, brow: Color, mood: Mood, gaze: Vector2
) -> void:
	for side: float in [-1.0, 1.0]:
		var eye: Vector2 = Vector2(4.8 * side, -3.5)
		var inner: Vector2 = Vector2(2.8 * side, -9.0)
		var outer: Vector2 = Vector2(7.2 * side, -9.2)
		if mood == Mood.PLEASED:
			canvas.draw_arc(eye + Vector2(0.0, 1.0), 2.4, PI, TAU, 10, LINE, 1.6, true)
		else:
			canvas.draw_circle(eye + gaze * Vector2(1.2, 0.8), 1.7, LINE, true, -1.0, true)
		if mood == Mood.RUEFUL:
			inner.y = -10.2
			outer.y = -7.9
		canvas.draw_line(inner, outer, brow, 1.4, true)
		if who == "William":
			canvas.draw_arc(eye, 4.3, 0.0, TAU, 24, LINE, 1.1, true)
	if who == "William":
		canvas.draw_line(Vector2(-0.8, -3.8), Vector2(0.8, -3.8), LINE, 1.1, true)
	match mood:
		Mood.PLEASED:
			canvas.draw_colored_polygon(_grin(), LINE)
		Mood.RUEFUL:
			canvas.draw_arc(Vector2(0.0, 6.5), 4.0, PI + 0.5, TAU - 0.5, 12, LINE, 1.6, true)
		_:
			canvas.draw_arc(Vector2(0.0, 0.0), 5.2, 0.55, PI - 0.55, 12, LINE, 1.6, true)


## Shoulders that go on below, for somebody behind a table.
static func _shoulders() -> PackedVector2Array:
	return _rounded(Rect2(-25.0, 11.0, 50.0, 60.0), 15.0)


## Round shoulders, cut to the frame so that nothing hangs out of it.
static func _framed_shoulders() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(17):
		var x: float = lerpf(-19.0, 19.0, index / 16.0)
		points.append(Vector2(x, 30.0 - sqrt(441.0 - x * x)))
	for index: int in range(17):
		var x: float = lerpf(19.0, -19.0, index / 16.0)
		points.append(Vector2(x, sqrt(870.0 - x * x)))
	return points


## Hair over the brow. [param part] moves the parting to one side.
static func _cap(at: Vector2, radius: float, part: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(21):
		points.append(at + Vector2.from_angle(lerpf(PI, TAU, index / 20.0)) * radius)
	points.append(at + Vector2(radius * part, -radius * 0.42))
	return points


static func _grin() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(13):
		points.append(Vector2(0.0, 1.4) + Vector2.from_angle(lerpf(0.0, PI, index / 12.0)) * 5.0)
	return points


static func _rounded(box: Rect2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var middles: Array[Vector2] = [
		box.position + Vector2(radius, radius),
		Vector2(box.end.x - radius, box.position.y + radius),
		box.end - Vector2(radius, radius),
		Vector2(box.position.x + radius, box.end.y - radius),
	]
	for corner: int in range(4):
		for step: int in range(7):
			var angle: float = PI + PI * 0.5 * (corner + step / 6.0)
			points.append(middles[corner] + Vector2.from_angle(angle) * radius)
	return points
