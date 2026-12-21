# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The stage around a full hand: the totals on the seat plates when the
## score is up, the match a host handed in and what "Play again" deals, the
## seed a table may show, and a session closed while the stage stays.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER

var _driver: HandSceneDriver
var _stage: HandStage
var _baseline: Array[Tween] = []


func before_test() -> void:
	_baseline = get_tree().get_processed_tweens()
	_driver = HandSceneDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_the_plates_follow_the_score_through_a_match_with_a_moon() -> void:
	# Seed 5 is a hand the bots shoot the moon on. The shooter's total drops.
	var settings: PlaySettings = _settings("5", Hearts.Visibility.OPEN)
	settings.values[HeartsSettings.FIRST_TRICK] = HeartsPolicies.FirstTrick.ANY_CARD
	settings.values[HeartsSettings.HEARTS_BREAKING] = HeartsPolicies.HeartsBreaking.ANY_TIME
	settings.values[HeartsSettings.MOON] = HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER
	settings.length_kind = MatchLength.Kind.FIXED_HANDS
	settings.hand_count = 2
	_start(settings)
	# The count never runs by itself here. The test ends it.
	_stage.hud.count_seconds = ExampleDriver.LONG_FLIGHT
	assert_bool(await _driver.play_to_score()).is_true()
	var first: ScoreBoard = _last_board()
	assert_bool(first.has_shooter).is_true()
	assert_bool(first.match_over).is_false()
	assert_array(first.totals_before).is_equal([0, 0, 0, 0])
	assert_int(first.totals_after.min()).is_equal(-26)
	assert_int(first.totals_after.max()).is_equal(0)
	# Before the count, the plates and the panel both show the old totals.
	_check_totals(first.totals_before)
	_stage.hud.halt()
	# After it, both show the new ones: a negative total and three zeros.
	_check_totals(first.totals_after)
	assert_str(_stage.hud.plate_text(first.shooter)).contains("Total -26")
	# The next hand is dealt with those totals on the plates.
	await _driver.act()
	await _driver.to_input()
	assert_int(_stage.session.observe().hand_number).is_equal(2)
	assert_bool(_stage.hud.is_score_shown()).is_false()
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.hud.plate_totals[seat]).is_equal(str(first.totals_after[seat]))
	assert_bool(await _driver.play_to_score()).is_true()
	var second: ScoreBoard = _last_board()
	assert_bool(second.match_over).is_true()
	assert_array(second.totals_before).is_equal(first.totals_after)
	_check_totals(second.totals_before)
	_stage.hud.halt()
	_check_totals(second.totals_after)
	assert_bool(second.totals_after.max() > 0).is_true()
	await _driver.act()
	assert_int(_driver.results.size()).is_equal(1)
	_check_totals(_driver.results[0].totals)


func test_the_plates_show_the_new_totals_when_the_count_is_off() -> void:
	_start(_settings("11", Hearts.Visibility.CONCEALED))
	assert_bool(await _driver.play_to_score()).is_true()
	var board: ScoreBoard = _last_board()
	assert_int(board.totals_after.max()).is_greater(0)
	_check_totals(board.totals_after)
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.hud.plate_text(seat)).contains("Hand %d" % board.taken[seat])
		assert_str(_stage.hud.plate_text(seat)).contains("Total %d" % board.totals_after[seat])
		assert_str(_stage.hud.plate_text(seat)).not_contains("cards")


func test_a_host_setup_is_what_the_table_describes_and_plays_again() -> void:
	var rules: HeartsRuleset = HeartsSettings.default_ruleset()
	HeartsSettings.find(HeartsSettings.QUEEN_POINTS).apply(rules, 7)
	HeartsSettings.find(HeartsSettings.MOON).apply(rules, HeartsPolicies.Moon.SUBTRACT_FROM_SHOOTER)
	var setup: HandSetup = HandSetup.seeded(
		rules, 77, Hearts.Visibility.CONCEALED, MatchLength.fixed_hands(2)
	)
	# The stage's own settings stay at the shipped defaults throughout.
	_stage = _driver.make()
	add_child(_stage)
	assert_bool(_stage.begin(setup).is_ok()).is_true()
	assert_bool(_stage.settings.rules_line() == "Standard rules.").is_true()
	await _driver.to_input()
	_check_host_table(setup)
	var dealt: Array[StringName] = _stage.board.hand_card_ids(LEARNER)
	var result: MatchResult = await _driver.play_out()
	assert_object(result).is_not_null()
	assert_int(result.hands_played).is_equal(2)
	assert_int(result.hands[0].score.points.max()).is_less_equal(13 + 7)
	assert_str(_stage.hud.score_seed_text).is_equal("Seed 77")
	# Enter on the last score: the same match again, not a default one.
	await _driver.press(KEY_ENTER)
	await _driver.to_input()
	assert_bool(_stage.hud.is_score_shown()).is_false()
	assert_object(_stage.setup).is_same(setup)
	assert_int(_stage.session.observe().hand_number).is_equal(1)
	assert_int(_stage.session.observe().visibility).is_equal(Hearts.Visibility.CONCEALED)
	_check_host_table(setup)
	assert_array(_stage.board.hand_card_ids(LEARNER)).is_equal(dealt)
	var again: MatchResult = await _driver.play_out()
	assert_object(again).is_not_null()
	assert_str(again.fingerprint()).is_equal(result.fingerprint())


func test_play_again_keeps_a_typed_seed_and_draws_a_new_one_for_a_random_deal() -> void:
	var settings: PlaySettings = _settings("31", Hearts.Visibility.CONCEALED)
	_start(settings)
	await _driver.to_input()
	var dealt: Array[StringName] = _stage.board.hand_card_ids(LEARNER)
	var first: HandSetup = _stage.setup
	assert_object(await _driver.play_out()).is_not_null()
	await _driver.press(KEY_ENTER)
	await _driver.to_input()
	assert_int(_stage.setup.seed_value).is_equal(31)
	assert_array(_stage.board.hand_card_ids(LEARNER)).is_equal(dealt)
	# With the seed field empty every match draws a seed of its own.
	settings.seed_text = ""
	assert_object(await _driver.play_out()).is_not_null()
	assert_str(_stage.hud.score_seed_text).is_equal("Seed 31")
	await _driver.press(KEY_ENTER)
	await _driver.to_input()
	var drawn: HandSetup = _stage.setup
	assert_object(drawn).is_not_same(first)
	assert_int(drawn.seed_value).is_equal(settings.last_seed)
	assert_int(drawn.seed_value).is_between(1, PlaySettings.MAX_SEED)
	# Concealed: not on the table during play, given with the score.
	assert_str(HandSceneDriver.all_text(_stage)).not_contains("Seed")
	assert_object(await _driver.play_out()).is_not_null()
	assert_str(_stage.hud.score_seed_text).is_equal("Seed %d" % drawn.seed_value)


func test_an_open_table_names_the_seed_it_was_dealt_from() -> void:
	_start(_settings("", Hearts.Visibility.OPEN))
	await _driver.to_input()
	var seed_value: int = _stage.setup.seed_value
	assert_int(seed_value).is_equal(_stage.settings.last_seed)
	assert_str(_stage.hud.facts_text()).contains("Seed %d  ·  hands face up" % seed_value)
	assert_str(_stage.hud.score_seed_text).is_empty()


func test_closing_during_the_count_takes_the_score_down() -> void:
	_start(_settings("11", Hearts.Visibility.OPEN))
	_stage.hud.count_seconds = ExampleDriver.LONG_FLIGHT
	assert_bool(await _driver.play_to_score()).is_true()
	assert_bool(_running().is_empty()).is_false()
	_stage.session.close()
	await _check_closed()


func test_closing_before_the_buttons_wake_keeps_them_asleep() -> void:
	_start(_settings("11", Hearts.Visibility.OPEN))
	_stage.hud.min_read_seconds = ExampleDriver.LONG_FLIGHT
	while await _driver.to_input() and _driver.phase() != HandObservation.Phase.HAND_RESULT_LINE:
		await _driver.act()
	assert_bool(_stage.hud.is_score_shown()).is_true()
	assert_bool(_stage.hud.is_score_ready()).is_false()
	assert_bool(_running().is_empty()).is_false()
	_stage.session.close()
	await _check_closed()


func test_closing_after_the_buttons_woke_releases_focus() -> void:
	_start(_settings("11", Hearts.Visibility.OPEN))
	assert_bool(await _driver.play_to_score()).is_true()
	assert_bool(get_viewport().gui_get_focus_owner() is Button).is_true()
	_stage.session.close()
	await _check_closed()


func test_closing_when_the_match_finishes_starts_no_new_match() -> void:
	_start(_settings("11", Hearts.Visibility.OPEN))
	_stage.match_finished.connect(func(_result: MatchResult) -> void: _stage.session.close())
	assert_bool(await _driver.play_to_score()).is_true()
	var setup: HandSetup = _stage.setup
	# Enter ends the match. The host closes the session as it hears of it.
	await _driver.press(KEY_ENTER)
	assert_int(_driver.results.size()).is_equal(1)
	assert_object(_stage.result).is_same(_driver.results[0])
	assert_object(_stage.setup).is_same(setup)
	await _check_closed()


## The table of the two-hand, queen-at-7, concealed match a host handed in.
func _check_host_table(setup: HandSetup) -> void:
	assert_object(_stage.setup).is_same(setup)
	var rules: String = _stage.hud.rules_text()
	assert_str(rules).contains(HeartsRuleText.goal_reminder(1, 7))
	assert_str(rules).contains("Changed rules.")
	assert_str(rules).contains("Points for the queen of spades: 7")
	assert_str(rules).contains("Shooting the moon: The shooter's score drops by the hand's total")
	assert_str(rules).not_contains("Standard rules.")
	assert_str(_stage.hud.facts_text()).contains("Hand 1 of 2")
	assert_str(_stage.hud.facts_text()).contains("Hands face down")
	assert_str(HandSceneDriver.all_text(_stage)).not_contains("Seed")
	assert_array(_stage.board.hand_card_ids(Hearts.Seat.EMILY)).is_empty()


## The stage is still in the tree, with nothing running and nothing that a
## press could start.
func _check_closed() -> void:
	await _driver.frames(4)
	assert_bool(is_instance_valid(_stage) and _stage.is_inside_tree()).is_true()
	assert_bool(_stage.is_closed()).is_true()
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.CLOSED)
	assert_bool(_stage.hud.is_score_shown()).is_false()
	assert_bool(_stage.hud.is_score_ready()).is_false()
	assert_str(_stage.hud.score_text()).is_empty()
	assert_str(_stage.hud.score_seed_text).is_empty()
	for button: Node in _stage.hud.find_children("*", "Button", true, false):
		assert_bool((button as Button).disabled).is_true()
		assert_bool((button as Button).is_visible_in_tree()).is_false()
	assert_object(get_viewport().gui_get_focus_owner()).is_null()
	assert_array(_running()).is_empty()
	var setup: HandSetup = _stage.setup
	var results: int = _driver.results.size()
	var digest: String = _stage.session.state_digest()
	_stage.hud.press_advance()
	for keycode: Key in [KEY_ENTER, KEY_SPACE, KEY_R, KEY_S]:
		await _driver.press(keycode)
	# A closed session starts nothing, and the stage does not pretend it did.
	assert_bool(_stage.begin().is_ok()).is_true()
	await _driver.frames(4)
	assert_object(_stage.setup).is_same(setup)
	assert_int(_driver.results.size()).is_equal(results)
	assert_str(_stage.session.state_digest()).is_equal(digest)
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.CLOSED)
	assert_bool(_stage.hud.is_score_shown()).is_false()
	assert_array(_running()).is_empty()


## The plates and the score panel both show exactly these totals.
func _check_totals(totals: Array[int]) -> void:
	for seat: Hearts.Seat in Hearts.seats():
		assert_str(_stage.hud.score_totals[seat]).is_equal(str(totals[seat]))
		assert_str(_stage.hud.plate_totals[seat]).is_equal(str(totals[seat]))


func _running() -> Array[Tween]:
	var running: Array[Tween] = []
	for tween: Tween in _driver.tweens_since(_baseline):
		if tween.is_valid() and tween.is_running():
			running.append(tween)
	return running


func _last_board() -> ScoreBoard:
	for index: int in range(_driver.lines.size() - 1, -1, -1):
		if _driver.lines[index].score_board != null:
			return _driver.lines[index].score_board
	return null


func _settings(seed_text: String, visibility: Hearts.Visibility) -> PlaySettings:
	var settings: PlaySettings = PlaySettings.plain()
	settings.seed_text = seed_text
	settings.visibility = visibility
	return settings


func _start(settings: PlaySettings) -> void:
	_stage = _driver.make(settings)
	add_child(_stage)
	assert_bool(_stage.begin().is_ok()).is_true()
