# SPDX-License-Identifier: MPL-2.0
extends Node
## What every scripted rendered run shares: the arguments, real key and
## mouse events through the engine's input queue, waiting on a condition,
## named screenshots and the list of checks. tools/drive/driver.gd and
## tools/drive/hand_driver.gd extend this by its path, so the three files
## also work side by side in the folder `just export-play` stages.

const TIMEOUT_SECONDS: float = 8.0
## The learner's cards end at y 550. A balloon may not rise above this.
const BALLOON_TOP_LIMIT: float = 540.0

var _arguments: Dictionary[String, String] = {}
var _failures: Array[String] = []
var _checks: int = 0
var _prefix: String = ""


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_arguments[pair[0]] = pair[1] if pair.size() > 1 else "1"
	# --skin=res://....tres shows the same run in another look.
	if _arguments.has("skin"):
		TableSkin.wear(load(_arguments["skin"]) as TableSkin)


func _announce(scene_name: String, route: String, method: String) -> void:
	_prefix = "%s-%s" % [scene_name, route]
	print(
		(
			"drive: scene=%s route=%s input=%s engine=%s"
			% [scene_name, route, method, Engine.get_version_info()["string"]]
		)
	)
	print(
		(
			"drive: features editor=%s template=%s"
			% [OS.has_feature("editor"), OS.has_feature("template")]
		)
	)
	var size: Vector2i = get_viewport().get_visible_rect().size
	print(
		(
			"drive: display %dx%d renderer=%s adapter=%s"
			% [
				size.x,
				size.y,
				RenderingServer.get_current_rendering_method(),
				RenderingServer.get_video_adapter_name()
			]
		)
	)


## Prints the verdict and quits. A run that stopped early has few checks,
## and that is a failure too.
func _finish(minimum_checks: int) -> void:
	# Audio mixes in real time even when --fixed-fps advances hundreds of
	# frames per second. Stop the last playback before draining the mixer.
	# Some of the clips last longer than the shutdown grace period.
	for node: Node in get_tree().root.find_children("*", "TableSound", true, false):
		(node as TableSound).halt()
	var deadline: int = Time.get_ticks_msec() + 650
	await _pause(0.65)
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await get_tree().process_frame
	for failure: String in _failures:
		printerr("DRIVE CHECK FAILED: %s" % failure)
	var passed: bool = _failures.is_empty() and _checks >= minimum_checks
	print("drive: %d checks, %d failed" % [_checks, _failures.size()])
	print("DRIVE OK" if passed else "DRIVE FAILED")
	get_tree().quit(0 if passed else 1)


## [param prepare] is called with the scene before it enters the tree.
func _open(path: String, prepare: Callable = Callable()) -> Node:
	var packed: PackedScene = load(path) as PackedScene
	var scene: Node = packed.instantiate()
	if prepare.is_valid():
		prepare.call(scene)
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	return scene


func _ids(card_ids: Array[StringName]) -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in card_ids:
		texts.append(String(card_id))
	return texts


func _check(passed: bool, what: String) -> void:
	_checks += 1
	if not passed:
		_failures.append(what)


func _until(condition: Callable) -> void:
	var waited: float = 0.0
	while waited < TIMEOUT_SECONDS:
		var met: bool = condition.call()
		if met:
			return
		await get_tree().process_frame
		waited += get_process_delta_time()
	_failures.append("timed out waiting at %s after %d checks" % [_prefix, _checks])


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame
	await _pause(0.12)


## Esc and then Leave, by the keys a person is shown.
func _leave_by_key() -> void:
	await _key(KEY_ESCAPE)
	var menus: Array[Node] = get_tree().root.find_children("*", "PauseMenu", true, false)
	_check(menus.size() == 1, "Esc pauses and does not leave")
	await _key(KEY_L)


func _move(point: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	# Input.parse_input_event takes window pixels, even on a scaled desktop.
	motion.position = get_viewport().get_final_transform() * point
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	await get_tree().process_frame
	await get_tree().process_frame


func _click(point: Vector2) -> void:
	await _move(point)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = get_viewport().get_final_transform() * point
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame
	await _pause(0.12)


## Presses on one point, moves to another and lets go: a drag attempt.
func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = get_viewport().get_final_transform() * (from if pressed else to)
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame
		if pressed:
			for step: int in range(1, 5):
				await _move(from.lerp(to, step / 4.0))
	await _pause(0.12)


## Waits until the short glints along an edge have ended: the light on a
## focused entry, under a name or along an opening page. A capture of a
## surface at rest is then the same frame in every run, which a kept
## baseline needs. Not for a capture of something in motion.
func _rest() -> void:
	var guard: int = 0
	while guard < 180 and _glinting():
		guard += 1
		await get_tree().process_frame
	_check(not _glinting(), "the surface came to rest for its capture")


func _glinting() -> bool:
	for found: Node in get_tree().root.find_children("*", "EdgeLight", true, false):
		if not (found as EdgeLight).is_idle():
			return true
	return false


func _shot(checkpoint: String) -> void:
	var directory: String = _arguments.get("shots", "")
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	for found: Node in get_tree().root.find_children("*", "LessonBalloon", true, false):
		var balloon: LessonBalloon = found as LessonBalloon
		# The low balloon of a full hand stands over the cards, not under
		# the table. Its place is checked where it is driven.
		if balloon.is_visible_in_tree() and not balloon.compact:
			# Its resting place: a line that arrives in the frame of the
			# shot is still sliding in, a few pixels lower.
			var box: Rect2 = balloon.home_rect()
			_check(
				box.position.y >= BALLOON_TOP_LIMIT and box.end.y <= 720.0,
				"the balloon stays under the table at %s: %s" % [checkpoint, box]
			)
	DirAccess.make_dir_recursive_absolute(directory)
	var path: String = directory.path_join("%s-%s.png" % [_prefix, checkpoint])
	var error: Error = get_viewport().get_texture().get_image().save_png(path)
	_check(error == OK, "saved %s" % path)
