# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Advice and the review of a scored hand at the full-hand table, by key.

var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())
	var settings: PlaySettings = PlaySettings.plain()
	settings.visibility = Hearts.Visibility.CONCEALED
	settings.seed_text = "11"
	_stage = _driver.make(settings)
	add_child(_stage)
	_stage.begin()


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_a_brings_advice_and_lights_the_cards() -> void:
	await _driver.to_input()
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	await _driver.press(KEY_A)
	assert_str(_stage.hud.line_text()).starts_with("Emily’s advice: You pass ")
	assert_int(_stage.board.highlighted_ids().size()).is_equal(3)
	await _driver.act()
	await _driver.to_input()
	assert_str(_stage.hud.line_text()).not_contains("advice")
	await _driver.press(KEY_A)
	assert_str(_stage.hud.line_text()).starts_with("Emily’s advice: You")
	var lit: Array[StringName] = _stage.board.highlighted_ids()
	assert_int(lit.size()).is_equal(1)
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	assert_array(_driver.leaks()).is_empty()


func test_a_scored_hand_can_be_looked_through_by_key() -> void:
	assert_bool(await _driver.play_to_score()).is_true()
	await _driver.press(KEY_T)
	assert_str(_stage.trick_panel.title_text()).starts_with("Trick 13 of 13")
	await _driver.press(KEY_RIGHT)
	assert_str(_stage.trick_panel.title_text()).starts_with("Trick 13 of 13")
	for number: int in range(12, 0, -1):
		await _driver.press(KEY_LEFT)
		assert_str(_stage.trick_panel.title_text()).starts_with("Trick %d of 13" % number)
		assert_int(_stage.trick_panel.card_ids().size()).is_equal(4)
	await _driver.press(KEY_ESCAPE)
	assert_bool(_stage.is_overlay_open()).is_false()
