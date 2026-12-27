# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Shortcuts and public reactions in the example shell.

var _driver: ExampleDriver
var _door: FrontDoor


func _open() -> void:
	_driver = ExampleDriver.new(get_tree())
	_door = FrontDoor.new()
	_door.store = FrontStore.new("")
	_door.next_seed = 7
	auto_free(_door)
	add_child(_door)
	await _driver.frames()


func test_shortcut_offers_a_single_trick_and_returns_to_hearts() -> void:
	await _open()
	assert_bool(_door.tile(&"hearts").has_focus()).is_true()
	await _driver.press(KEY_L)
	var menu: MainMenu = _door.current as MainMenu
	assert_bool(menu.current is LessonStage).is_true()
	await _driver.press(KEY_ESCAPE)
	assert_object(menu.current).is_null()
	await _driver.press(KEY_ESCAPE)
	assert_object(_door.current).is_null()
	assert_bool(_door.tile(&"hearts").has_focus()).is_true()


func test_shortcut_resumes_the_waiting_deal_instead_of_overwriting_it() -> void:
	await _open()
	_door.open_lobby(Duel.GameId.GIN)
	(_door.current as Lobby).button(&"play").pressed.emit()
	var stage: DuelStage = _door.current as DuelStage
	DuelTablePlayer.new(stage).to_turn()
	stage.exit_requested.emit()
	_door.show_games()
	var shortcut: Button = _door.get_node("Games/Invitation") as Button
	assert_str(shortcut.text).contains("Gin Rummy")
	await _driver.press(KEY_L)
	stage = _door.current as DuelStage
	assert_int(stage.setup.rules.game).is_equal(Duel.GameId.GIN)
	assert_int(stage.setup.seed_value).is_equal(7)


func test_a_small_sweep_gets_a_reaction_without_moving_a_reduced_motion_table() -> void:
	var stage: DuelStage = DuelTables.make(DuelSetup.of(Duel.GameId.CASSINO, 7))
	stage.reduced_motion = true
	stage.muted = true
	auto_free(stage)
	add_child(stage)
	var event: DuelEvent = DuelEvent.new()
	event.kind = &"sweep"
	event.side = Duel.Seat.LEARNER
	event.points = 1
	var plate: DuelPlate = stage.plates[event.side]
	stage._feel(event, DuelReactions.key_for(event))
	assert_int(stage.room.mood_of(stage.setup.name_of_opponent())).is_equal(
		CharacterArt.Mood.RUEFUL
	)
	assert_object(plate._shine).is_null()
	stage.set_reduced_motion(false)
	stage._feel(event, DuelReactions.key_for(event))
	assert_object(plate._shine).is_not_null()
	stage.set_reduced_motion(true)
	assert_object(plate._shine).is_null()


func test_replay_goal_changes_after_a_sweep_and_after_a_shutout() -> void:
	var panel: DuelResultPanel = DuelResultPanel.new()
	auto_free(panel)
	panel.result = DuelResult.new()
	panel.result.game = Duel.GameId.CASSINO
	assert_str(panel.challenge()).contains("ace")
	panel.result.scores[0] = 4
	assert_str(panel.challenge()).contains("Clear")
	panel.figures["Sweeps"] = 1
	assert_str(panel.challenge()).contains("27")


func test_an_empty_cribbage_show_is_no_cause_for_celebration() -> void:
	var stage: DuelStage = DuelTables.make(DuelSetup.of(Duel.GameId.CRIBBAGE, 7))
	stage.muted = true
	auto_free(stage)
	add_child(stage)
	var event: DuelEvent = DuelEvent.new()
	event.kind = &"show"
	event.side = Duel.Seat.OPPONENT
	stage._feel(event, DuelReactions.key_for(event))
	assert_int(stage.room.mood_of(stage.setup.name_of_opponent())).is_equal(
		CharacterArt.Mood.RUEFUL
	)
	assert_object(stage.plates[event.side]._shine).is_null()
