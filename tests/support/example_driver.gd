# SPDX-License-Identifier: MPL-2.0
class_name ExampleDriver
extends RefCounted
## Sends real key events to an example scene in a headless test and waits
## for the scene to react. Pointer checks need a display and live in
## tools/drive/driver.gd.
##
## Waiting is by condition, never by a guess at how long something takes.
## A headless run may draw thousands of frames a second or, on a loaded
## runner, a handful, so every wait here needs both enough frames and
## enough time before it gives up. A test that needs a card in the air
## uses [constant LONG_FLIGHT] and waits for the flight to start.

const LESSON_PATH: String = "res://examples/lesson/lesson.tscn"
const HOST_PATH: String = "res://examples/host/host.tscn"
## A flight no test outlives. It ends when the test cancels or changes it.
const LONG_FLIGHT: float = 60.0
const MINIMUM_FRAMES: int = 240

var tree: SceneTree


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


## A lesson stage that waits for begin, with animations and the read guard
## switched off unless the test asks for them.
static func make_stage(move_seconds: float = 0.0, read_seconds: float = 0.0) -> LessonStage:
	var packed: PackedScene = load(LESSON_PATH)
	var stage: LessonStage = packed.instantiate()
	stage.autostart = false
	stage.trick = load(HeartsFixture.LAST_CLUB_PATH)
	stage.ready.connect(tune_stage.bind(stage, move_seconds, read_seconds), CONNECT_ONE_SHOT)
	return stage


static func tune_stage(stage: LessonStage, move_seconds: float, read_seconds: float) -> void:
	stage.board.move_seconds = move_seconds
	stage.board.settle_seconds = move_seconds
	stage.balloon.min_read_seconds = read_seconds


## Answers the opening objective line the way one advance press would, in
## the same frame. Returns false unless that line was up and is now gone.
## Tests about the objective itself press a real key instead.
static func read_objective(stage: LessonStage) -> bool:
	var observation: LessonObservation = stage.session.observe()
	if (
		observation.phase != LessonObservation.Phase.INTRO_LINE
		or observation.line_key != LessonLine.INTRO_OBJECTIVE
		or not stage.balloon.is_waiting()
	):
		return false
	stage.balloon.advance_requested.emit()
	return stage.session.observe().phase != LessonObservation.Phase.INTRO_LINE


func frames(count: int = 2) -> void:
	for _index: int in range(count):
		await tree.process_frame


func seconds(duration: float) -> void:
	await tree.create_timer(duration).timeout


func key_down(keycode: Key) -> void:
	_send(keycode, true)
	await frames()


## A repeat of a held key, as the window system sends it.
func key_echo(keycode: Key) -> void:
	_send(keycode, true, true)
	await frames()


func key_up(keycode: Key) -> void:
	_send(keycode, false)
	await frames()


func press(keycode: Key) -> void:
	await key_down(keycode)
	await key_up(keycode)


## Queue successive key presses without letting an animation tick between them.
func press_in_frame(keys: Array[Key]) -> void:
	for key: Key in keys:
		_send(key, true)
		_send(key, false)
	await frames()


## Esc, then the entry of the pause that leaves, when a pause came up.
func leave() -> void:
	await press(KEY_ESCAPE)
	if has_pause():
		await press(KEY_L)


## R, and R once more when the table asks whether that is meant.
func deal_again() -> void:
	await press(KEY_R)
	if has_pause():
		await press(KEY_R)


func has_pause() -> bool:
	return not tree.root.find_children("*", "PauseMenu", true, false).is_empty()


## Waits until the condition holds. Gives up, and returns false, only
## after [param timeout] seconds and [constant MINIMUM_FRAMES] frames.
func until(condition: Callable, timeout: float = 10.0) -> bool:
	var started: int = Time.get_ticks_msec()
	var waited: int = 0
	while true:
		var met: bool = condition.call()
		if met:
			return true
		if waited >= MINIMUM_FRAMES and Time.get_ticks_msec() - started > timeout * 1000.0:
			return false
		await tree.process_frame
		waited += 1
	return false


## Presses Space on every waiting line until the learner must act or the
## result panel shows. Returns false if neither happens in time.
func advance_to_input(stage: LessonStage, timeout: float = 20.0) -> bool:
	var started: int = Time.get_ticks_msec()
	var waited: int = 0
	while not stage.board.is_input_enabled() and not stage.is_result_shown():
		if waited >= 2 * MINIMUM_FRAMES and Time.get_ticks_msec() - started > timeout * 1000.0:
			return false
		if stage.balloon.is_waiting():
			await press(KEY_SPACE)
			waited += 4
		else:
			await tree.process_frame
			waited += 1
	return true


## Presses Space on waiting lines until the table starts moving this card
## to the trick. The card is then in the air if the flight is a long one.
## Returns the card's node, or null if it never left.
func launch(stage: LessonStage, card_id: StringName) -> Card:
	var started: Array[StringName] = []
	var note: Callable = func(card: Card, _seat: Hearts.Seat) -> void: started.append(card.card_id)
	stage.board.play_started.connect(note)
	var began: int = Time.get_ticks_msec()
	var waited: int = 0
	while not started.has(card_id):
		if waited >= MINIMUM_FRAMES and Time.get_ticks_msec() - began > 10000:
			break
		if stage.balloon.is_waiting():
			await press(KEY_SPACE)
			waited += 4
		else:
			await tree.process_frame
			waited += 1
	stage.board.play_started.disconnect(note)
	return stage.board.card_node(card_id) if started.has(card_id) else null


## Runs every tween the scene started since [param baseline] to its end
## now, however long it was set to take. A test that held a flight with
## [constant LONG_FLIGHT] lets it land this way, without waiting.
func finish_tweens(baseline: Array[Tween]) -> void:
	for tween: Tween in tweens_since(baseline):
		if tween.is_valid() and tween.is_running():
			tween.custom_step(LONG_FLIGHT * 1000.0)


## The tweens the tree is running now that were not in [param baseline].
## Take the baseline before the scene under test exists, so the result
## holds only what that scene started.
func tweens_since(baseline: Array[Tween]) -> Array[Tween]:
	var fresh: Array[Tween] = []
	for tween: Tween in tree.get_processed_tweens():
		if not baseline.has(tween):
			fresh.append(tween)
	return fresh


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


func _send(keycode: Key, pressed: bool, echo: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
