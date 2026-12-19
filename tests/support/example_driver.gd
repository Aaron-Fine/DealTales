# SPDX-License-Identifier: MPL-2.0
class_name ExampleDriver
extends RefCounted
## Sends real key events to an example scene in a headless test and waits
## for the scene to react. Pointer checks need a display and live in
## tools/drive/driver.gd.

const LESSON_PATH: String = "res://examples/lesson/lesson.tscn"
const HOST_PATH: String = "res://examples/host/host.tscn"

var tree: SceneTree


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


## A lesson stage that waits for begin, with animations and the read guard
## switched off unless the test asks for them.
static func make_stage(move_seconds: float = 0.0, read_seconds: float = 0.0) -> LessonStage:
	var packed: PackedScene = load(LESSON_PATH)
	var stage: LessonStage = packed.instantiate()
	stage.autostart = false
	stage.ready.connect(tune_stage.bind(stage, move_seconds, read_seconds), CONNECT_ONE_SHOT)
	return stage


static func tune_stage(stage: LessonStage, move_seconds: float, read_seconds: float) -> void:
	stage.board.move_seconds = move_seconds
	stage.board.settle_seconds = move_seconds
	stage.balloon.min_read_seconds = read_seconds


func frames(count: int = 2) -> void:
	for _index: int in range(count):
		await tree.process_frame


func seconds(duration: float) -> void:
	await tree.create_timer(duration).timeout


func key_down(keycode: Key) -> void:
	_send(keycode, true)
	await frames()


func key_up(keycode: Key) -> void:
	_send(keycode, false)
	await frames()


func press(keycode: Key) -> void:
	await key_down(keycode)
	await key_up(keycode)


## Waits until the condition holds. Returns false after two seconds.
func until(condition: Callable) -> bool:
	var waited: int = 0
	while waited < 240:
		var met: bool = condition.call()
		if met:
			return true
		await tree.process_frame
		waited += 1
	return false


## Presses Space on every waiting line until the learner must act or the
## result panel shows. Gives up after about four seconds.
func advance_to_input(stage: LessonStage) -> void:
	var waited: int = 0
	while waited < 480 and not stage.board.is_input_enabled() and not stage.is_result_shown():
		if stage.balloon.is_waiting():
			await press(KEY_SPACE)
			waited += 4
		else:
			await tree.process_frame
			waited += 1


## Moves keyboard focus to a learner card with the arrow keys.
func focus_card(stage: LessonStage, card_id: String) -> void:
	var order: Array[StringName] = stage.board.hand_card_ids(Hearts.Seat.LEARNER)
	var guard: int = 0
	while String(stage.board.focused_card_id()) != card_id and guard < 8:
		var at: int = order.find(stage.board.focused_card_id())
		var target: int = order.find(StringName(card_id))
		await press(KEY_RIGHT if target > at else KEY_LEFT)
		guard += 1


## Plays a whole run by keyboard and stops at the result panel.
func play_through(stage: LessonStage, card_id: String) -> void:
	await advance_to_input(stage)
	await focus_card(stage, card_id)
	await press(KEY_ENTER)
	await advance_to_input(stage)


func _send(keycode: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
