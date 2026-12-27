# SPDX-License-Identifier: MPL-2.0
class_name TrickEffect
extends Node2D
## Only the public settlement supplied with a line can start this effect.

const LIFETIME: float = 1.2
const COUNT_SECONDS: float = 0.65

var _age: float = 0.0
var _queen: Vector2
var _recipient: Vector2
var _points: int
var _burst: bool
var _board: TableBoard


func begin(board: TableBoard, line: LessonLine) -> void:
	_board = board
	var result: TrickResult = line.trick_result
	_recipient = TableBoard.HAND_ORIGINS[result.winner] + Vector2(198, 67)
	_points = result.points
	_burst = line.key == LessonLine.RESULT_QUEEN_TAKEN and line.card != null
	if _burst:
		var queen: Card = board.card_node(line.card.id)
		_burst = queen != null
		if _burst:
			_queen = queen.global_position - board.global_position + TableBoard.CARD_SIZE * 0.5


## True while the sparks, the shake or the count are still on screen.
func is_burst_active() -> bool:
	return _burst and _age < LIFETIME


## The count the effect shows at this moment, or nothing once it has faded.
func count_text() -> String:
	if not is_burst_active():
		return ""
	return "+%d" % roundi(_points * (1.0 - pow(1.0 - minf(_age / COUNT_SECONDS, 1.0), 2.0)))


## Sweep copies still on their way to the taker.
func sweep_count() -> int:
	return get_child_count()


func _process(delta: float) -> void:
	advance(delta)


## Moves the effect on by [param delta] seconds. The engine calls this once
## a frame. A test can stop processing and step the effect itself.
func advance(delta: float) -> void:
	_age += delta
	if _burst and _age < 0.25:
		_board.position = Vector2(sin(80.0 * _age), cos(63.0 * _age)) * (0.25 - _age) * 12.0
	else:
		_board.position = Vector2.ZERO
	queue_redraw()
	if _age >= LIFETIME:
		set_process(false)


func _draw() -> void:
	if not is_burst_active():
		return
	if _age < COUNT_SECONDS:
		_sparks(_age / COUNT_SECONDS)
	var point: Vector2 = _recipient + Vector2(-389, 18.0 - 25.0 * _age)
	var ink: Color = Color(TableSkin.worn().accent, 1.0 - smoothstep(0.87, 1.2, _age))
	draw_string(
		TableSkin.worn().interface_bold_font,
		point,
		count_text(),
		HORIZONTAL_ALIGNMENT_CENTER,
		80,
		36,
		ink
	)


func _sparks(t: float) -> void:
	for index: int in range(36):
		var ray: Vector2 = Vector2.RIGHT.rotated(index * 2.4)
		var radius: float = 60.0 + (55.0 + float(index % 7) * 10.0) * (1.0 - pow(1.0 - t, 3.0))
		var point: Vector2 = _queen + ray * radius + Vector2.DOWN * t * t * 60.0
		if point.y < 224 or (point.x < 847 and point.y < 383):
			continue
		var color: Color = Color(TableSkin.worn().accent if index % 3 else Color.WHITE, 1.0 - t * t)
		draw_line(point, point + ray * 11.0 * (1.0 - t), color, 3.0, true)
		if index % 4 == 0:
			SuitArt.draw(self, PlayingCard.Suit.DIAMONDS, point, 7.0 - 4.0 * t, color)


func sweep(cards: Array[Card]) -> void:
	for card: Card in cards:
		var copy: LessonCardFace = LessonCardFace.new()
		copy.card_resource = card.card_data
		copy.card_size = Vector2i(TableBoard.CARD_SIZE)
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
		copy.pivot_offset = TableBoard.CARD_SIZE * 0.5
		add_child(copy)
		copy.global_position = card.global_position
		var tween: Tween = copy.create_tween().set_parallel()
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(copy, "position", _recipient - copy.pivot_offset, 0.34)
		tween.tween_property(copy, "scale", Vector2.ONE * 0.55, 0.34)
		tween.tween_property(copy, "rotation", 0.18, 0.34)
		tween.tween_property(copy, "modulate:a", 0.0, 0.14).set_delay(0.2)
		tween.chain().tween_callback(copy.queue_free)
