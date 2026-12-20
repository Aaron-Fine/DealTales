# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Groundwork for H01: for a fixed seed and the learner's recorded actions,
## the scene's typed result equals the headless runner's, under the default
## rules and under changed ones.

var _driver: HandSceneDriver
var _stage: HandStage


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await get_tree().process_frame


func test_the_default_rules_match_the_runner() -> void:
	await _compare(PlaySettings.new(), 11)


func test_a_concealed_two_hand_match_matches_the_runner() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.visibility = Hearts.Visibility.CONCEALED
	settings.length_kind = MatchLength.Kind.FIXED_HANDS
	settings.hand_count = 2
	await _compare(settings, 21)


func test_changed_first_trick_breaking_and_moon_match_the_runner() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.values[HeartsSettings.FIRST_TRICK] = HeartsPolicies.FirstTrick.ANY_CARD
	settings.values[HeartsSettings.HEARTS_BREAKING] = HeartsPolicies.HeartsBreaking.ANY_TIME
	settings.values[HeartsSettings.MOON] = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	# Seed 5 is a hand the bots shoot the moon on.
	await _compare(settings, 5)


func test_no_pass_changed_points_and_queen_breaking_match_the_runner() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.values[HeartsSettings.PASS_CYCLE] = HeartsPolicies.PassCycle.NONE
	settings.values[HeartsSettings.PASS_COUNT] = 0
	settings.values[HeartsSettings.HEART_POINTS] = 2
	settings.values[HeartsSettings.QUEEN_POINTS] = 20
	settings.values[HeartsSettings.HEARTS_BREAKING] = (
		HeartsPolicies.HeartsBreaking.HEART_OR_QUEEN_PLAYED
	)
	settings.length_kind = MatchLength.Kind.FIXED_HANDS
	settings.hand_count = 2
	await _compare(settings, 33)


func test_always_left_to_a_low_target_matches_the_runner() -> void:
	var settings: PlaySettings = PlaySettings.new()
	settings.values[HeartsSettings.PASS_CYCLE] = HeartsPolicies.PassCycle.ALWAYS_LEFT
	settings.values[HeartsSettings.TARGET_SCORE] = 30
	settings.length_kind = MatchLength.Kind.TO_TARGET
	await _compare(settings, 8)


func _compare(settings: PlaySettings, seed_value: int) -> void:
	settings.seed_text = str(seed_value)
	_driver = HandSceneDriver.new(get_tree())
	_stage = _driver.make(settings)
	add_child(_stage)
	assert_bool(_stage.begin().is_ok()).is_true()
	var setup: HandSetup = _stage.setup
	var result: MatchResult = await _driver.play_out(2000)
	assert_object(result).is_not_null()
	if result == null:
		return
	# H03: whatever the length, the match ends with one typed result.
	assert_int(_driver.results.size()).is_equal(1)
	assert_int(result.length.kind).is_equal(settings.length_kind)
	var runner: HeartsRunner = HeartsRunner.new()
	var headless: MatchResult = runner.run(setup, HandSceneDriver.learner_actions(result))
	assert_str(runner.failure).is_empty()
	assert_object(headless).is_not_null()
	assert_str(result.fingerprint()).is_equal(headless.fingerprint())
	assert_array(result.totals).is_equal(headless.totals)
	assert_array(result.score_deltas).is_equal(headless.score_deltas)
	assert_array(result.winners).is_equal(headless.winners)
	assert_array(result.cue_ids).is_equal(headless.cue_ids)
	assert_int(result.hands_played).is_equal(headless.hands_played)
	for index: int in range(result.hands.size()):
		assert_str(result.hands[index].fingerprint()).is_equal(headless.hands[index].fingerprint())
	# The panel shows the result's own totals.
	var rows: PackedStringArray = _stage.hud.score_text().split("\n")
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(rows[seat + 1]).ends_with(str(result.totals[seat]))
