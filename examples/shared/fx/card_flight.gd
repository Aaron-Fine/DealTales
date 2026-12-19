# SPDX-License-Identifier: MPL-2.0
class_name CardFlight
extends RefCounted


## Simple Cards owns the returned tween and reports arrival after its last frame.
static func travel(card: Card, target: Vector2, duration: float) -> Tween:
	if duration <= 0.0:
		return null
	var flight: Tween = card.create_tween()
	flight.tween_method(_frame.bind(card, card.position, target), 0.0, 1.0, duration)
	return flight


static func _frame(t: float, card: Card, origin: Vector2, target: Vector2) -> void:
	card.z_index = 50 if t < 1.0 else card.get_index()
	var air: float = sin(PI * t) if t < 1.0 else 0.0
	var distance: Vector2 = target - origin
	var direction: float = 1.0 if distance.x >= 0.0 else -1.0
	card.position = (
		origin.lerp(target, smoothstep(0.0, 1.0, t)) + Vector2(14.0 * direction, -28.0) * air
	)
	card.scale = Vector2.ONE * (1.0 + air * 0.105)
	card.rotation = direction * air * cos(PI * t * 0.83) * 0.21
	var face: LessonCardFace = card.get_layout() as LessonCardFace
	if face != null:
		face.trail = -distance.limit_length(360.0).rotated(-card.rotation) * air * 0.25
		face.queue_redraw()
