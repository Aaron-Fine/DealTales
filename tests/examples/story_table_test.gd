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
		page.hint()
		page.hint()
		page.answer(page.exercise.best())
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
