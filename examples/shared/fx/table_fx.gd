# SPDX-License-Identifier: MPL-2.0
class_name TableFx
extends Node2D
## Short effects for the full-hand table: a sweep of cards to a seat, card
## backs passing between seats, sparks, a running count, a heart that
## breaks and the moon. All of it is presentation. Nothing here is reported
## to a session, and [method clear] removes every trace at once.

enum Kind { BURST = 1, COUNT = 2, HEART = 3, MOON = 4 }

const LIFE: Dictionary[Kind, float] = {
	Kind.BURST: 0.65,
	Kind.COUNT: 1.2,
	Kind.HEART: 0.9,
	Kind.MOON: 1.8,
}
const SHAKE_SECONDS: float = 0.25
const MINI: Vector2 = Vector2(48.0, 67.0)

## Moved a few pixels while a burst shakes the table. Put back by itself.
var shaken: Control
var _marks: Array[Mark] = []
var _shake: float = 0.0
var _shake_power: float = 0.0


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	clear()


## True when nothing is drawn and no copy is on its way.
func is_idle() -> bool:
	return _marks.is_empty() and get_child_count() == 0 and _shake <= 0.0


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


## Removes every effect now and puts the shaken node back.
func clear() -> void:
	_marks.clear()
	_shake = 0.0
	if is_instance_valid(shaken):
		shaken.position = Vector2.ZERO
	for child: Node in get_children():
		remove_child(child)
		child.free()
	set_process(false)
	queue_redraw()


## Sparks from a point, with a short shake of the table.
func burst(at: Vector2) -> void:
	_add(Kind.BURST, at, 0)
	_shake = SHAKE_SECONDS
	_shake_power = 12.0


## "+13" running up beside a seat.
func count(at: Vector2, points: int) -> void:
	_add(Kind.COUNT, at, points)


## A heart that swells and splits: hearts are broken.
func heart(at: Vector2) -> void:
	_add(Kind.HEART, at, 0)


## The big one: rings, two waves of sparks and a crescent over a seat.
func moon(at: Vector2) -> void:
	_add(Kind.MOON, at, 0)
	_shake = SHAKE_SECONDS * 1.6
	_shake_power = 18.0


## Copies of the given cards fly to a point, shrink and fade. The cards
## themselves may be freed at once.
func sweep(cards: Array[Card], to: Vector2, seconds: float) -> void:
	for card: Card in cards:
		var copy: LessonCardFace = LessonCardFace.new()
		copy.card_resource = card.card_data
		copy.card_size = Vector2i(card.size)
		_fly(copy, card.global_position - global_position, to, seconds, 0.5)


## Card backs travel from one seat to another, one after the other.
func backs(from: Vector2, to: Vector2, how_many: int, seconds: float) -> void:
	for index: int in range(how_many):
		var copy: LessonCardFace = LessonCardFace.new()
		copy.card_size = Vector2i(MINI)
		var start: Vector2 = from - MINI * 0.5 + Vector2(12.0 * (index - 1), 0.0)
		_fly(copy, start, to, seconds, 1.0, 0.06 * index)


## Moves the effects on by [param delta] seconds. The engine calls this
## once a frame. A test can stop processing and step it.
func advance(delta: float) -> void:
	for mark: Mark in _marks:
		mark.age += delta
	_marks = _marks.filter(_is_alive)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		if is_instance_valid(shaken):
			var swing: Vector2 = Vector2(sin(80.0 * _shake), cos(63.0 * _shake))
			shaken.position = swing * _shake * _shake_power if _shake > 0.0 else Vector2.ZERO
	queue_redraw()
	if _marks.is_empty() and _shake <= 0.0:
		set_process(false)


func _process(delta: float) -> void:
	advance(delta)


func _is_alive(mark: Mark) -> bool:
	return mark.age < mark.life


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
	wait: float = 0.0
) -> void:
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.still = true
	add_child(copy)
	copy.position = from
	copy.pivot_offset = copy.size * 0.5
	var tween: Tween = copy.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(copy, "position", to - copy.pivot_offset, seconds).set_delay(wait)
	tween.tween_property(copy, "scale", Vector2.ONE * shrink, seconds).set_delay(wait)
	tween.tween_property(copy, "rotation", 0.18, seconds).set_delay(wait)
	tween.tween_property(copy, "modulate:a", 0.0, seconds * 0.4).set_delay(wait + seconds * 0.6)
	tween.chain().tween_callback(copy.queue_free)


func _draw() -> void:
	for mark: Mark in _marks:
		var t: float = clampf(mark.age / mark.life, 0.0, 1.0)
		match mark.kind:
			Kind.BURST:
				_sparks(mark.at, t, 36, 60.0)
			Kind.COUNT:
				_draw_count(mark)
			Kind.HEART:
				_draw_heart(mark.at, t)
			Kind.MOON:
				_draw_moon(mark.at, t)


func _sparks(at: Vector2, t: float, rays: int, reach: float) -> void:
	for index: int in range(rays):
		var ray: Vector2 = Vector2.RIGHT.rotated(index * 2.4)
		var radius: float = reach + (55.0 + float(index % 7) * 10.0) * (1.0 - pow(1.0 - t, 3.0))
		var point: Vector2 = at + ray * radius + Vector2.DOWN * t * t * 60.0
		var color: Color = Color(ExampleStyle.ACCENT if index % 3 else Color.WHITE, 1.0 - t * t)
		draw_line(point, point + ray * 11.0 * (1.0 - t), color, 3.0, true)
		if index % 4 == 0:
			SuitArt.draw(self, PlayingCard.Suit.DIAMONDS, point, 7.0 - 4.0 * t, color)


func _draw_count(mark: Mark) -> void:
	var ink: Color = Color(ExampleStyle.ACCENT, 1.0 - smoothstep(0.87, 1.2, mark.age))
	var point: Vector2 = mark.at + Vector2(-60.0, -25.0 * mark.age)
	var font: Font = ExampleStyle.INTERFACE_BOLD_FONT
	draw_string_outline(
		font, point, mark.count_text(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, 6, Color.BLACK
	)
	draw_string(font, point, mark.count_text(), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, ink)


func _draw_heart(at: Vector2, t: float) -> void:
	var fade: float = 1.0 - smoothstep(0.55, 1.0, t)
	var radius: float = 26.0 + 46.0 * (1.0 - pow(1.0 - t, 3.0))
	var split: float = 14.0 * smoothstep(0.3, 1.0, t)
	var red: Color = Color(LessonCardFace.RED_INK, 0.9 * fade)
	SuitArt.draw(self, PlayingCard.Suit.HEARTS, at + Vector2(-split, 0.0), radius, red)
	# The crack: a pale zigzag down the middle.
	var crack: PackedVector2Array = PackedVector2Array()
	for index: int in range(6):
		var side: float = 7.0 if index % 2 == 0 else -7.0
		crack.append(at + Vector2(side, -radius + index * radius * 0.4))
	draw_polyline(crack, Color(ExampleStyle.TEXT, fade), 3.0 + split * 0.4, true)


func _draw_moon(at: Vector2, t: float) -> void:
	var fade: float = 1.0 - smoothstep(0.7, 1.0, t)
	for ring: int in range(3):
		var grown: float = clampf(t * 1.6 - ring * 0.18, 0.0, 1.0)
		if grown > 0.0:
			var ink: Color = Color(ExampleStyle.ACCENT, (1.0 - grown) * 0.9)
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
	draw_polyline(crescent, Color(ExampleStyle.ACCENT, fade), 2.0, true)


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
