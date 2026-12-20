# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Restart and close at any moment of a full hand: during the deal, the
## pass, a card's flight, the collection of a trick and at the score. Each
## leaves a whole fresh table and nothing of the interrupted one.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

var _driver: HandSceneDriver
var _stage: HandStage
var _baseline: Array[Tween] = []


func before_test() -> void:
	_baseline = get_tree().get_processed_tweens()
	_driver = HandSceneDriver.new(get_tree())
	var settings: PlaySettings = PlaySettings.new()
	settings.seed_text = "11"
	settings.visibility = Hearts.Visibility.OPEN
	_stage = _driver.make(settings)
	add_child(_stage)


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await get_tree().process_frame


func test_restart_during_the_deal() -> void:
	_stage.board.deal_stagger = ExampleDriver.LONG_FLIGHT
	_stage.begin()
	await _driver.frames()
	assert_bool(_stage.board.dealing).is_true()
	# Nothing can be chosen while the cards arrive.
	await _driver.press(KEY_ENTER)
	await _driver.press(KEY_P)
	assert_array(_stage.board.selected_ids()).is_empty()
	assert_int(_stage.session.observe().refusal_count).is_equal(0)
	_stage.board.deal_stagger = 0.0
	await _restart_and_check()


func test_restart_while_choosing_the_pass() -> void:
	_stage.begin()
	await _driver.to_input()
	var plan: Array[StringName] = HandSceneDriver.highest(_driver.learner_cards(), 3)
	await _driver.pick(plan[0])
	await _driver.pick(plan[1])
	await _restart_and_check()
	for node: Card in _stage.board.hand_nodes(LEARNER):
		assert_str((node.get_layout() as LessonCardFace).tag).is_empty()


func test_restart_during_the_exchange() -> void:
	_stage.begin()
	await _driver.to_input()
	_stage.board.sweep_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pass_cards(HandSceneDriver.highest(_driver.learner_cards(), 3))
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_bool(_stage.board.fx.is_idle()).is_false()
	_stage.board.sweep_seconds = 0.0
	await _restart_and_check()


func test_restart_while_a_card_is_in_the_air() -> void:
	_stage.begin()
	await _to_first_turn()
	_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pick(HandSceneDriver.lowest(_stage.session.observe().legal_cards))
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.ANIMATING)
	assert_int(_stage.board.trick_card_ids().size()).is_equal(1)
	_stage.board.move_seconds = 0.0
	await _restart_and_check()


func test_restart_while_a_trick_is_collected() -> void:
	_stage.begin()
	await _to_first_turn()
	_stage.board.hold_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pick(HandSceneDriver.lowest(_stage.session.observe().legal_cards))
	await _driver.to_phase(HandObservation.Phase.COLLECTING)
	assert_int(_stage.board.trick_card_ids().size()).is_equal(4)
	assert_array(_stage.board.highlighted_ids()).is_not_empty()
	_stage.board.hold_seconds = 0.0
	await _restart_and_check()


func test_restart_at_the_score_plays_the_same_hand_again() -> void:
	_stage.begin()
	# The result arrives when the score is answered. Restart before that.
	assert_bool(await _driver.play_to_score()).is_true()
	assert_bool(_stage.hud.is_score_shown()).is_true()
	assert_array(_driver.results).is_empty()
	await _restart_and_check()
	var result: MatchResult = await _driver.play_out()
	assert_object(result).is_not_null()
	assert_int(result.hands_played).is_equal(1)
	assert_int(_driver.results.size()).is_equal(1)


func test_a_restarted_hand_is_dealt_the_same_cards() -> void:
	_stage.begin()
	await _driver.to_input()
	var dealt: Array[StringName] = _stage.board.hand_card_ids(LEARNER)
	await _driver.act()
	await _driver.to_input()
	await _driver.act()
	await _driver.press(KEY_R)
	await _driver.to_input()
	assert_array(_stage.board.hand_card_ids(LEARNER)).is_equal(dealt)
	assert_int(_driver.results.size()).is_equal(0)


func test_closing_at_any_moment_leaves_nothing_running() -> void:
	_stage.begin()
	await _to_first_turn()
	_stage.board.move_seconds = ExampleDriver.LONG_FLIGHT
	_stage.board.hold_seconds = ExampleDriver.LONG_FLIGHT
	await _driver.pick(HandSceneDriver.lowest(_stage.session.observe().legal_cards))
	assert_array(_driver.tweens_since(_baseline)).is_not_empty()
	_stage.free()
	await _driver.frames()
	for tween: Tween in _driver.tweens_since(_baseline):
		assert_bool(tween.is_valid() and tween.is_running()).is_false()
	assert_array(get_tree().root.find_children("*", "Card", true, false)).is_empty()
	assert_array(get_tree().root.find_children("*", "AudioStreamPlayer", true, false)).is_empty()


## Presses R and requires a whole fresh table with nothing left over.
func _restart_and_check() -> void:
	var old: Array[Tween] = _driver.tweens_since(_baseline)
	await _driver.press(KEY_R)
	await _driver.frames(4)
	var observation: HandObservation = _stage.session.observe()
	assert_int(observation.tricks_settled).is_equal(0)
	assert_array(observation.cue_ids).is_empty()
	assert_array(observation.trick).is_empty()
	assert_array(_stage.board.trick_card_ids()).is_empty()
	assert_array(_stage.board.highlighted_ids()).is_empty()
	assert_array(_stage.board.selected_ids()).is_empty()
	assert_bool(_stage.hud.is_score_shown()).is_false()
	assert_bool(_stage.board.fx.is_idle()).is_true()
	for tween: Tween in old:
		assert_bool(tween.is_valid() and tween.is_running()).is_false()
	for seat: Hearts.Seat in Hearts.seats():
		assert_int(_stage.board.hand_nodes(seat).size()).is_equal(13)
	assert_int(_stage.find_children("*", "Card", true, false).size()).is_equal(52)
	await _driver.to_input()
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(_stage.board.input_mode).is_equal(HandBoard.Mode.PASS)
	assert_array(_driver.results).is_empty()


func _to_first_turn() -> void:
	await _driver.to_input()
	await _driver.act()
	await _driver.to_input()
