# SPDX-License-Identifier: MPL-2.0
extends Node
## Run in a fresh engine process. The caller checks stderr through process exit.
## A display also exercises the pointer at a non-native scale and offset.


func _ready() -> void:
	_play.call_deferred()


func _play() -> void:
	var host: StoryTable = StoryTable.new()
	add_child(host)
	host.set_anchors_preset(Control.PRESET_TOP_LEFT)
	host.position = Vector2(70, 40)
	host.size = Vector2(960, 600)
	host.muted = true
	host.reduced_motion = true
	var example: CardEncounter = load("res://examples/host/station_game.tres")
	var beat: CardEncounter = example.duplicate() as CardEncounter
	beat.duel_target = 0
	beat.fixed_seed = 23
	var pointer: bool = DisplayServer.get_name() != "headless"
	if pointer:
		await get_tree().create_timer(0.5).timeout
		print(
			"host: window=",
			get_window().size,
			" viewport=",
			get_viewport().get_visible_rect(),
			" mouse=",
			get_viewport().get_mouse_position()
		)
	var count: int = 0
	for cycle: int in range(3):
		for game: CardEncounter.Game in CardEncounter.Game.values():
			beat.game = game
			if not beat.play(host):
				_fail("Could not start game %d" % game)
				return
			await get_tree().process_frame
			await get_tree().process_frame
			var stage: Control = host.table
			var old: WeakRef = weakref(stage)
			if pointer and cycle == 0 and not await _notebook(stage):
				_fail("Notebook pointer check failed in game %d" % game)
				return
			stage.emit_signal(&"exit_requested")
			await get_tree().process_frame
			if host.table != null or old.get_ref() != null:
				_fail("Game %d still attached or alive after exit" % game)
				return
			count += 1
	host.queue_free()
	await get_tree().process_frame
	print("HOST OK games=%d pointer=%s" % [count, pointer])
	get_tree().quit()


func _notebook(stage: Control) -> bool:
	var hearts: HandStage = stage as HandStage
	var duel: DuelStage = stage as DuelStage
	var notes: Button = (
		hearts.hud.tools.button(&"notes") if hearts != null else duel.tool_button(&"notes")
	)
	await _click(notes)
	var page: RulesScreen = hearts.rules_screen if hearts != null else duel.covers.rules_screen
	if page == null or page.heading_text != "Notebook":
		return false
	await _click(page.back_button())
	return hearts.rules_screen == null if hearts != null else duel.covers.rules_screen == null


func _click(button: Button) -> void:
	var point: Vector2 = (
		get_viewport().get_final_transform()
		* button.get_global_transform_with_canvas()
		* (button.size * 0.5)
	)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	await get_tree().process_frame
	print(
		"host: target=",
		button.name,
		" point=",
		point,
		" hover=",
		get_viewport().gui_get_hovered_control(),
		" actual=",
		get_viewport().get_mouse_position()
	)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
