# SPDX-License-Identifier: MPL-2.0
class_name TableFx
extends Node2D
## Short effects for the full-hand table: a sweep of cards to a seat, card
## backs passing between seats, sparks, a running count, a heart that
## breaks and the moon. All of it is presentation. Nothing here is reported
## to a session, and [method clear] removes every trace at once.

enum Kind { BURST = 1, COUNT = 2, HEART = 3, MOON = 4, PRAISE = 5 }

const LIFE: Dictionary[Kind, float] = {
	Kind.BURST: 0.65,
	Kind.COUNT: 1.2,
	Kind.HEART: 0.9,
	Kind.MOON: 1.8,
	Kind.PRAISE: 0.86,
}

const MINI: Vector2 = Vector2(48.0, 67.0)
## How far a swept card rises out of the straight line, in pixels.
const BOW: float = 26.0
## How far a passed back is drawn toward the middle of the table at the
## height of its flight, as a share of the way there from its straight line.
const INWARD_PULL: float = 0.4
## Half the height of the breaking heart at its largest, unless asked.
const HEART_REACH: float = 56.0
## How far each half of the heart moves aside, as a share of its reach.
const HEART_SPLIT: float = 0.25
const BURST_INK: Color = Color("171329")

var fast: bool = false
## Reduced motion: numbers appear and fade in place.
var still: bool = false

var _marks: Array[Mark] = []
var _halves: Array[PackedVector2Array] = []
var _crack: PackedVector2Array


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	clear()


## True when nothing is drawn and no copy is on its way.
func is_idle() -> bool:
	return _marks.is_empty() and get_child_count() == 0


## How many effects of one kind are on screen.
func count_of(kind: Kind) -> int:
	var found: int = 0
	for mark: Mark in _marks:
		if mark.kind == kind:
			found += 1
	return found


## The text of the running count that is on screen, or nothing.
func count_text() -> String:
	for mark: Mark in _marks:
		if mark.kind == Kind.COUNT:
			return mark.count_text()
	return ""


## Removes every effect now.
func clear() -> void:
	_marks.clear()
	for child: Node in get_children():
		remove_child(child)
		child.free()
	set_process(false)
	queue_redraw()


## Sparkles rise over a point: the learner's plate, for a praised play.
func praise(at: Vector2) -> void:
	_add(Kind.PRAISE, at, 0)


## Sparks from a point on the table.
func burst(at: Vector2) -> void:
	_add(Kind.BURST, at, 0)


## "+13" running up beside a seat.
func count(at: Vector2, points: int) -> void:
	_add(Kind.COUNT, at, points)


## A heart that swells and splits: hearts are broken. [param reach] is
## half its height in pixels when fully grown. See [method heart_box].
func heart(at: Vector2, reach: float = HEART_REACH) -> void:
	if _halves.is_empty():
		_cut_heart()
	_add(Kind.HEART, at, roundi(reach))


## The most room a heart of this reach takes around a point, split and all.
static func heart_box(at: Vector2, reach: float) -> Rect2:
	var half: Vector2 = Vector2(reach * (1.0 + HEART_SPLIT), reach)
	return Rect2(at - half, half * 2.0)


## Where each effect of one kind was asked for.
func points_of(kind: Kind) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	for mark: Mark in _marks:
		if mark.kind == kind:
			found.append(mark.at)
	return found


## The big one: rings, two waves of sparks and a crescent over a seat.
func moon(at: Vector2) -> void:
	_add(Kind.MOON, at, 0)


## Copies of the given cards fly to a point, shrink and fade. The cards
## themselves may be freed at once.
func sweep(cards: Array[Card], to: Vector2, seconds: float) -> void:
	for card: Card in cards:
		var copy: LessonCardFace = LessonCardFace.new()
		copy.card_resource = card.card_data
		copy.card_size = Vector2i(card.size)
		var center: Vector2 = card.get_global_transform() * card.pivot_offset - global_position
		copy.scale = card.scale
		copy.rotation = card.rotation
		_fly(copy, center - card.size * 0.5, to, seconds, 0.5)


## Card backs travel from one seat to another, one after the other. Their
## path bends toward [param inward], the middle of the table, so a back
## leaves and arrives from the table's side of a seat and keeps off the
## names and counts that stand around the edge.
func backs(from: Vector2, to: Vector2, how_many: int, seconds: float, inward: Vector2) -> void:
	var bend: Vector2 = (inward - (from + to) * 0.5) * INWARD_PULL
	for index: int in range(how_many):
		var copy: LessonCardFace = LessonCardFace.new()
		copy.card_size = Vector2i(MINI)
		var start: Vector2 = from - MINI * 0.5 + Vector2(12.0 * (index - 1), 0.0)
		_fly(copy, start, to, seconds, 1.0, seconds * 0.11 * index, bend)


## Stops the effects of one kind at one moment of their life,
## [param seconds] in, until [method release], and ends every other kind:
## a capture then shows the same frame every time. An effect asked for
## meanwhile runs, and lets the held ones run on.
func hold_at(kind: Kind, seconds: float) -> void:
	var index: int = _marks.size()
	while index > 0:
		index -= 1
		var mark: Mark = _marks[index]
		if mark.kind == kind:
			mark.age = minf(seconds, mark.life * 0.99)
		else:
			_marks.remove_at(index)
	set_process(false)
	queue_redraw()


## Lets what [method hold_at] stopped run on.
func release() -> void:
	set_process(not _marks.is_empty())


## Moves the effects on by [param delta] seconds. The engine calls this
## once a frame. A test can stop processing and step it.
func advance(delta: float) -> void:
	var index: int = _marks.size()
	while index > 0:
		index -= 1
		var mark: Mark = _marks[index]
		mark.age += delta * (2.5 if fast else 1.0)
		if mark.age >= mark.life:
			_marks.remove_at(index)
	queue_redraw()
	if _marks.is_empty():
		set_process(false)


func _process(delta: float) -> void:
	advance(delta)


func _add(kind: Kind, at: Vector2, value: int) -> void:
	var mark: Mark = Mark.new()
	mark.kind = kind
	mark.at = at
	mark.value = value
	mark.life = LIFE[kind]
	_marks.append(mark)
	set_process(true)
	queue_redraw()


func _fly(
	copy: LessonCardFace,
	from: Vector2,
	to: Vector2,
	seconds: float,
	shrink: float,
	wait: float = 0.0,
	bend: Vector2 = Vector2.UP * BOW
) -> void:
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.still = true
	add_child(copy)
	copy.position = from
	copy.pivot_offset = copy.size * 0.5
	var tween: Tween = copy.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var travel: Vector2 = to - copy.pivot_offset - from
	tween.tween_method(_arc.bind(copy, from, travel, bend), 0.0, 1.0, seconds).set_delay(wait)
	tween.tween_property(copy, "scale", Vector2.ONE * shrink, seconds).set_delay(wait)
	tween.tween_property(copy, "rotation", 0.18, seconds).set_delay(wait)
	tween.tween_property(copy, "modulate:a", 0.0, seconds * 0.4).set_delay(wait + seconds * 0.6)
	tween.chain().tween_callback(copy.queue_free)


func _arc(t: float, copy: LessonCardFace, origin: Vector2, travel: Vector2, bend: Vector2) -> void:
	var lift: float = sin(t * PI)
	copy.position = origin + travel * t + bend * lift
	copy.trail = -travel.limit_length(320.0).rotated(-copy.rotation) * lift * 0.22
	copy.queue_redraw()


func _draw() -> void:
	for mark: Mark in _marks:
		var t: float = clampf(mark.age / mark.life, 0.0, 1.0)
		match mark.kind:
			Kind.PRAISE:
				_draw_praise(mark.at, t)
			Kind.BURST:
				var ink: Color = Color(BURST_INK, 0.68 * (1.0 - t))
				draw_arc(mark.at, 82.0 + 60.0 * t, 0, TAU, 64, ink, 14.0 * (1.0 - t), true)
				_sparks(mark.at, t, 24, 72.0)
			Kind.COUNT:
				_draw_count(mark)
			Kind.HEART:
				_draw_heart(mark.at, t, float(mark.value))
			Kind.MOON:
				_draw_moon(mark.at, t)


func _draw_praise(at: Vector2, t: float) -> void:
	var fade: float = 1.0 - smoothstep(0.52, 1.0, t)
	var gold: Color = Color(TableSkin.worn().accent, fade)
	var white: Color = Color(TableSkin.worn().text, fade)
	for i: int in range(15):
		var u: float = clampf(t * 1.32 - (i % 4) * 0.09, 0.0, 1.0)
		var p: Vector2 = at + Vector2((i * 53) % 165 - 82, -36 - ease(u, 0.4) * (16 + i % 5 * 7))
		var r: float = sin(PI * u) * (3.0 + i % 4)
		draw_line(p - Vector2.UP * r, p + Vector2.UP * r, gold, 1.7, true)
		draw_line(p - Vector2.RIGHT * r * 0.68, p + Vector2.RIGHT * r * 0.68, white, 1.5, true)


func _sparks(at: Vector2, t: float, rays: int, reach: float) -> void:
	for index: int in range(rays):
		var ray: Vector2 = Vector2.RIGHT.rotated(index * 2.4)
		var radius: float = reach + (55.0 + float(index % 7) * 10.0) * (1.0 - pow(1.0 - t, 3.0))
		var point: Vector2 = at + ray * radius + Vector2.DOWN * t * t * 60.0
		var color: Color = Color(TableSkin.worn().accent if index % 3 else Color.WHITE, 1.0 - t * t)
		draw_line(point, point + ray * 11.0 * (1.0 - t), color, 3.0, true)
		if index % 4 == 0:
			SuitArt.draw(self, PlayingCard.Suit.DIAMONDS, point, 7.0 - 4.0 * t, color)


func _draw_count(mark: Mark) -> void:
	var ink: Color = Color(TableSkin.worn().accent, 1.0 - smoothstep(0.87, 1.2, mark.age))
	var point: Vector2 = mark.at + Vector2(-60.0, 0.0 if still else -25.0 * mark.age)
	var font: Font = TableSkin.worn().interface_bold_font
	draw_string_outline(
		font, point, mark.count_text(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, 6, Color.BLACK
	)
	draw_string(font, point, mark.count_text(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, ink)


func _draw_heart(at: Vector2, t: float, reach: float) -> void:
	var fade: float = 1.0 - smoothstep(0.55, 1.0, t)
	var radius: float = reach * (0.4 + 0.6 * (1.0 - pow(1.0 - t, 3.0)))
	var split: float = reach * HEART_SPLIT * smoothstep(0.3, 1.0, t)
	var red: Color = Color(TableSkin.worn().hearts, 0.95 * fade)
	for half: int in range(2):
		var side: float = -1.0 if half == 0 else 1.0
		draw_set_transform(
			at + Vector2(side * split, 0), side * split * 0.009, Vector2.ONE * radius
		)
		draw_colored_polygon(_halves[half], red)
		draw_polyline(_crack, Color(TableSkin.worn().text, fade), 1.6 / radius, true)
	draw_set_transform(Vector2.ZERO)


## The suit's path starts in the cleft and reaches its tip halfway
## around. Give each half the same jagged seam, in suit coordinates.
func _cut_heart() -> void:
	var outline: PackedVector2Array = SuitArt.polygons(PlayingCard.Suit.HEARTS)[0]
	var tip: int = outline.size() >> 1
	_crack = PackedVector2Array(
		[
			outline[0],
			Vector2(-0.1, -0.12),
			Vector2(0.08, 0.08),
			Vector2(-0.06, 0.29),
			Vector2(0.05, 0.5),
			outline[tip]
		]
	)
	var left: PackedVector2Array = outline.slice(tip + 1)
	var right: PackedVector2Array = outline.slice(1, tip)
	left.append_array(_crack)
	right.reverse()
	right.append_array(_crack)
	_halves = [left, right]


func _draw_moon(at: Vector2, t: float) -> void:
	var fade: float = 1.0 - smoothstep(0.7, 1.0, t)
	for ring: int in range(3):
		var grown: float = clampf(t * 1.6 - ring * 0.18, 0.0, 1.0)
		if grown > 0.0:
			var ink: Color = Color(TableSkin.worn().accent, (1.0 - grown) * 0.9)
			draw_arc(at, 30.0 + 250.0 * grown, 0.0, TAU, 64, ink, 6.0 * (1.0 - grown) + 1.0, true)
	_sparks(at, minf(t * 1.5, 1.0), 48, 50.0)
	if t > 0.25:
		_sparks(at, minf((t - 0.25) * 1.5, 1.0), 30, 120.0)
	# A crescent: the outline of one disc with another bitten out of it.
	var crescent: PackedVector2Array = PackedVector2Array()
	var size: float = 44.0 * (0.6 + 0.4 * smoothstep(0.0, 0.25, t))
	for index: int in range(25):
		crescent.append(at + Vector2.UP.rotated(PI * index / 24.0) * size * Vector2(-1.0, 1.0))
	for index: int in range(24, -1, -1):
		var inner: Vector2 = Vector2.UP.rotated(PI * index / 24.0) * size
		crescent.append(at + Vector2(-inner.x * 0.45, inner.y))
	draw_colored_polygon(crescent, Color(Color.WHITE, fade))
	draw_polyline(crescent, Color(TableSkin.worn().accent, fade), 2.0, true)


class Mark:
	extends RefCounted
	var kind: Kind = Kind.BURST
	var at: Vector2
	var value: int = 0
	var age: float = 0.0
	var life: float = 1.0

	func count_text() -> String:
		var run: float = 1.0 - pow(1.0 - minf(age / 0.65, 1.0), 2.0)
		return "%+d" % roundi(value * run)
