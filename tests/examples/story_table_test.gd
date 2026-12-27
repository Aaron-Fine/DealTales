# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite

var _host: StoryTable
var _save: Dictionary
var _endings: Array[StoryTable.Outcome] = []


func before_test() -> void:
	_save = {}
	_endings.clear()
	_host = StoryTable.new()
	add_child(_host)
	_host.left.connect(_keep)
	_host.between.connect(func(_scores: Array[int], data: Dictionary) -> void: _keep(data))
	_host.ended.connect(
		func(outcome: StoryTable.Outcome, _scores: Array[int]) -> void: _endings.append(outcome)
	)


func after_test() -> void:
	_host.free()
	await get_tree().process_frame


func _keep(data: Dictionary) -> void:
	assert_object(_host.table).is_null()
	_save = JSON.parse_string(JSON.stringify(data))


func test_duels_use_the_novels_slot_and_reject_another_encounter() -> void:
	for game: Duel.GameId in Duel.games():
		var setup: DuelSetup = DuelSetup.of(game, 23)
		assert_bool(_host.start_duel(&"train", setup)).is_true()
		var table: DuelStage = _host.table as DuelStage
		var player: DuelTablePlayer = DuelTablePlayer.new(table)
		assert_bool(player.to_turn()).is_true()
		var hand: Array[PlayingCard] = table.session.view().hand
		table.exit_requested.emit()
		assert_bool(_host.resume(&"other", _save)).is_false()
		assert_bool(_host.resume(&"train", _save)).is_true()
		table = _host.table as DuelStage
		assert_bool(DuelTablePlayer.new(table).to_turn()).is_true()
		assert_array(table.session.view().hand).is_equal(hand)
		table.exit_requested.emit()
		await get_tree().process_frame


func test_story_can_branch_between_deals_and_finish_once() -> void:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.CRIBBAGE, 22)
	setup.rules.choose(CribbageGame.TARGET, 31)
	assert_bool(_host.start_duel(&"board", setup)).is_true()
	for i: int in range(12):
		var table: DuelStage = _host.table as DuelStage
		var player: DuelTablePlayer = DuelTablePlayer.new(table)
		for turn: int in range(40):
			assert_bool(player.to_turn()).is_true()
			if not table.is_choosing():
				break
			assert_bool(player.make(table.session.advise().move)).is_true()
		if table.result_panel != null:
			table.result_panel.first_button().pressed.emit()
			break
		table.press_action(&"next")
		await get_tree().process_frame
		assert_bool(_host.resume(&"board", _save)).is_true()
	assert_bool(_save.is_empty()).is_false()
	assert_object(_host.table).is_null()
	assert_int(_endings.size()).is_equal(1)


func test_hearts_honors_the_host_switches_and_returns_them_on_exit() -> void:
	_host.fast = true
	_host.muted = true
	_host.reduced_motion = true
	var setup: HandSetup = HostHandStory.make_setup(15, Hearts.Visibility.CONCEALED)
	assert_bool(_host.start_hearts(&"pier", setup)).is_true()
	var table: HandStage = _host.table as HandStage
	assert_bool(table.fast and table.muted and table.reduced_motion).is_true()
	assert_bool(table.hud.quick).is_true()
	table.fast = false
	table.exit_requested.emit()
	assert_bool(_host.fast).is_false()
	assert_bool(_host.muted and _host.reduced_motion).is_true()


func test_hearts_returns_between_hands_and_round_trips_random_state() -> void:
	var driver: HandSceneDriver = HandSceneDriver.new(get_tree())
	var setup: HandSetup = HostHandStory.make_setup(15, Hearts.Visibility.CONCEALED)
	assert_bool(_host.start_hearts(&"harbour", setup)).is_true()
	driver.adopt(_host.table as HandStage)
	assert_bool(await driver.play_to_score()).is_true()
	await driver.answer_score()
	assert_bool(_host.resume(&"harbour", _save)).is_true()
	var next: HandStage = _host.table as HandStage
	assert_int(next.session.observe().hand_number).is_equal(2)
	next.exit_requested.emit()


func test_practice_and_progress_stay_separate() -> void:
	var page: StudyRoom = StudyRoom.new()
	page.store = FrontStore.new("")
	add_child(page)
	for topic: CardExercise.Topic in CardExercise.Topic.values():
		page.start(topic)
		await get_tree().process_frame
		await get_tree().process_frame
		var strip: Control = page._column.get_node("Position") as Control
		var first: LessonCardFace = strip.get_child(1).get_child(0) as LessonCardFace
		assert_object(CardPicture.card_of(first)).is_equal(page.exercise.hand[0])
		assert_bool(strip.get_global_rect().end.x <= 1280.0).is_true()
		page.hint()
		page.hint()
		page.answer(page.exercise.best())
		await get_tree().process_frame
		await get_tree().process_frame
		assert_bool(page._column.get_global_rect().end.y <= 720.0).is_true()
		assert_bool(page.store.progress_text("gin", true).contains("No completed")).is_true()
	var book: TableJournal = TableJournal.new(&"gin")
	book.assisted = true
	book.add("Knocks")
	page.store.track(book, false)
	assert_str(page.store.progress_text("gin", true)).contains("Knocks 1")
	assert_str(page.store.progress_text("gin", false)).contains("No completed")
	page.free()


func test_notebook_and_hints_do_not_advance_the_table() -> void:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.CASSINO, 21)
	assert_bool(_host.start_duel(&"pier", setup)).is_true()
	var table: DuelStage = _host.table as DuelStage
	var player: DuelTablePlayer = DuelTablePlayer.new(table)
	assert_bool(player.to_turn()).is_true()
	var initial: String = table.session.view().fingerprint()
	var hints: Array[String] = []
	for step: int in range(3):
		table.covers.pause()
		table.covers.pause_menu.button(PauseMenu.HINT).pressed.emit()
		hints.append(table.balloon.line_text())
		table.balloon.advance_requested.emit()
	assert_str(hints[0]).is_not_equal(hints[1])
	assert_str(hints[1]).is_not_equal(hints[2])
	assert_bool(table.journal.assisted).is_true()
	table.covers.open_rules(true)
	assert_str(table.covers.rules_screen.selected_key()).is_equal("empty")
	table.covers.close_page()
	assert_str(table.session.view().fingerprint()).is_equal(initial)
	assert_bool(player.make(table.session.advise().move)).is_true()
	assert_bool(player.to_turn()).is_true()
	assert_int(table.journal.hint_level).is_equal(0)
	table.covers.open_rules(true)
	assert_str(table.covers.rules_screen.selected_key()).is_not_equal("review")
	table.covers.close_page()
	table.exit_requested.emit()


func test_completed_deal_offers_review_and_does_not_repeat_progress() -> void:
	var setup: DuelSetup = DuelSetup.of(Duel.GameId.GIN, 23)
	setup.rules.choose(GinGame.TARGET, 1)
	var stage: DuelStage = DuelTables.make(setup)
	add_child(stage)
	var player: DuelTablePlayer = DuelTablePlayer.new(stage)
	for i: int in range(150):
		assert_bool(player.to_turn()).is_true()
		if stage.result_panel != null:
			break
		if stage.is_choosing():
			player.make(stage.session.advise().move)
		else:
			stage.press_action(&"next")
	assert_object(stage.result_panel).is_not_null()
	var initial: Dictionary = stage.journal.measures.duplicate()
	stage.result_panel.review_requested.emit()
	assert_str(stage.covers.rules_screen.selected_key()).is_equal("review")
	stage.covers.close_page()
	assert_dict(stage.journal.measures).is_equal(initial)
	stage.free()


func test_author_can_duplicate_a_resource_without_changing_the_front_door() -> void:
	var chapter: CardEncounter = load("res://examples/host/station_game.tres")
	assert_str(chapter.destination(StoryTable.Outcome.WON)).is_equal("clerk_shares_the_map")
	assert_bool(chapter.play(_host)).is_true()
	var stage: DuelStage = _host.table as DuelStage
	assert_int(stage.setup.rules.value(&"target")).is_equal(31)
	assert_bool(DuelTablePlayer.new(stage).to_turn()).is_true()
	stage.exit_requested.emit()
	var other: CardEncounter = chapter.duplicate() as CardEncounter
	other.game = CardEncounter.Game.GIN
	assert_bool(other.play(_host, _save)).is_false()
	assert_bool(chapter.play(_host, _save)).is_true()


func test_story_fits_a_resized_panel_and_restores_focus() -> void:
	var prior: Button = Button.new()
	add_child(prior)
	prior.grab_focus()
	_host.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_host.size = Vector2(800, 600)
	var chapter: CardEncounter = CardEncounter.new()
	chapter.encounter_id = &"resize"
	for game: CardEncounter.Game in CardEncounter.Game.values():
		chapter.game = game
		assert_bool(chapter.play(_host)).is_true()
		await get_tree().process_frame
		assert_vector(_host.table.size).is_equal(Vector2(1280, 720))
		assert_vector(_host.table.get_global_rect().size).is_equal(Vector2(800, 450))
		assert_vector(_host.table.get_global_rect().position).is_equal(
			_host.global_position + Vector2(0, 75)
		)
		_host.size = Vector2(1920, 900)
		assert_vector(_host.table.get_global_rect().size).is_equal(Vector2(1600, 900))
		assert_vector(_host.table.get_global_rect().position).is_equal(
			_host.global_position + Vector2(160, 0)
		)
		_host.table.emit_signal("exit_requested")
		assert_bool(prior.has_focus()).is_true()
		_host.size = Vector2(800, 600)
	prior.free()


func test_more_advances_the_open_hint_without_playing_a_card() -> void:
	assert_bool(_host.start_duel(&"pier", DuelSetup.of(Duel.GameId.CASSINO, 21))).is_true()
	var table: DuelStage = _host.table as DuelStage
	assert_bool(DuelTablePlayer.new(table).to_turn()).is_true()
	var initial: String = table.session.view().fingerprint()
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_G
	for step: int in range(3):
		table._unhandled_key_input(key)
		assert_bool(table.balloon.is_waiting()).is_true()
		assert_int(table.journal.hint_level).is_equal(mini(step + 1, 2))
	assert_bool(table.balloon.line_text().contains("G ·")).is_false()
	assert_str(table.session.view().fingerprint()).is_equal(initial)


func test_tools_fit_both_skins_and_hidden_tables_ignore_input() -> void:
	var previous: TableSkin = TableSkin.worn()
	var daylight: TableSkin = load("res://examples/skins/daylight/daylight.tres")
	for skin: TableSkin in [previous, daylight]:
		TableSkin.wear(skin)
		var chapter: CardEncounter = CardEncounter.new()
		chapter.encounter_id = &"toolbar"
		for game: CardEncounter.Game in CardEncounter.Game.values():
			chapter.game = game
			assert_bool(chapter.play(_host)).is_true()
			await get_tree().process_frame
			var tools: HBoxContainer
			if _host.table is HandStage:
				tools = (_host.table as HandStage).hud.tools
			else:
				tools = _host.table.get_node("Tools") as HBoxContainer
			assert_float(tools.position.x + tools.get_combined_minimum_size().x).is_less_equal(
				1260.0
			)
			for label: String in ["G  Hint", "A  Advice", "N  Notes", "Esc  Pause"]:
				var found: bool = false
				for child: Node in tools.get_children():
					if (
						child is Button
						and (child as Button).text == label
						and (child as Button).visible
					):
						found = true
				assert_bool(found).is_true()
			_host.hide()
			assert_bool(_host.table.can_process()).is_false()
			_host.show()
			assert_bool(_host.table.can_process()).is_true()
			_host.table.emit_signal("exit_requested")
	TableSkin.wear(previous)


func test_progress_separates_coaching_figures_and_links_to_the_drill() -> void:
	var page: StudyRoom = StudyRoom.new()
	page.store = FrontStore.new("")
	add_child(page)
	var book: TableJournal = TableJournal.new(&"gin")
	book.add("Knocks")
	book.add("Deadwood at knock", 7)
	page.store.track(book, true)
	assert_str(page._next_goal("gin")).contains("With help")
	assert_str(page._next_goal("gin")).contains("7.0 deadwood")
	book = TableJournal.new(&"gin")
	book.add("Knocks")
	book.add("Deadwood at knock", 2)
	page.store.track(book, false)
	page._progress("gin")
	assert_str(page._next_goal("gin")).contains("Solo")
	assert_str(page._next_goal("gin")).contains("2.0 deadwood")
	var practice: Button = page._column.get_child(-2) as Button
	practice.pressed.emit()
	assert_int(page.topic).is_equal(CardExercise.Topic.KNOCK)
	page._back()
	assert_object(page.exercise).is_null()
	assert_str(page._return_game).is_equal("gin")
	assert_int(page.store.progress_count("gin", true, "Hands")).is_equal(1)
	page.free()
