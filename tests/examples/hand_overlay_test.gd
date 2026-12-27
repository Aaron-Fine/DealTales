# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## While the rules page or the last trick covers the table, nothing under
## it takes a key or keyboard focus, whenever the cover went up: while
## cards were being chosen to pass, on the learner's turn, with a line
## waiting, over the score and its read guard, and at the end of a match.
## And a new match or a restart takes the cover down.

const OPEN: Hearts.Visibility = Hearts.Visibility.OPEN
const OFF: Commentary.Level = Commentary.Level.OFF
const PASS_INPUT: HandObservation.Phase = HandObservation.Phase.PASS_INPUT
const LEARNER_INPUT: HandObservation.Phase = HandObservation.Phase.LEARNER_INPUT
const TEACHING_LINE: HandObservation.Phase = HandObservation.Phase.TEACHING_LINE
const RESULT_LINE: HandObservation.Phase = HandObservation.Phase.HAND_RESULT_LINE
const KEYS: Array[Key] = [
	KEY_ENTER, KEY_SPACE, KEY_P, KEY_RIGHT, KEY_ENTER, KEY_HOME, KEY_ENTER, KEY_S, KEY_C, KEY_R
]

var _driver: HandSceneDriver
var _stage: HandStage


func before_test() -> void:
	_driver = HandSceneDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_rules_opened_while_the_cards_arrive_keep_the_pass_out_of_reach() -> void:
	_begin(11, OFF)
	_stage.board.deal_stagger = 0.004
	_stage.restart()
	assert_bool(_stage.board.dealing).is_true()
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_not_null()
	assert_bool(await _driver.until(func() -> bool: return not _stage.board.dealing)).is_true()
	assert_int(_driver.phase()).is_equal(PASS_INPUT)
	await _hammer()
	assert_array(_stage.board.selected_ids()).is_empty()
	assert_int(_driver.phase()).is_equal(PASS_INPUT)
	# Closing gives the keyboard to a card, and the pass works again.
	await _driver.press(KEY_ESCAPE)
	assert_object(_stage.rules_screen).is_null()
	assert_str(String(_stage.board.focused_card_id())).is_not_empty()
	await _driver.act()
	assert_int(_driver.phase()).is_not_equal(PASS_INPUT)


func test_rules_opened_while_a_bot_plays_keep_the_learners_turn_out_of_reach() -> void:
	_begin(11, OFF)
	assert_bool(await _driver.to_phase(PASS_INPUT)).is_true()
	_stage.board.sweep_seconds = 1.0
	await _driver.pass_cards(HandSceneDriver.highest(_driver.learner_cards(), 3))
	assert_int(_driver.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_not_null()
	assert_bool(await _driver.to_phase(LEARNER_INPUT)).is_true()
	await _driver.frames(4)
	var held: int = _driver.learner_cards().size()
	await _hammer()
	assert_int(_driver.phase()).is_equal(LEARNER_INPUT)
	assert_int(_driver.learner_cards().size()).is_equal(held)
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_null()
	assert_str(String(_stage.board.focused_card_id())).is_not_empty()
	await _driver.act()
	assert_int(_driver.learner_cards().size()).is_equal(held - 1)


func test_the_last_trick_opened_on_the_learners_turn_keeps_the_cards_out_of_reach() -> void:
	_begin(11, OFF)
	assert_bool(await _to_second_trick()).is_true()
	var held: int = _driver.learner_cards().size()
	var focused: StringName = _stage.board.focused_card_id()
	await _driver.press(KEY_T)
	assert_bool(_stage.trick_panel.is_open()).is_true()
	await _hammer([KEY_RIGHT, KEY_P, KEY_HOME, KEY_S, KEY_C, KEY_R, KEY_F, KEY_M, KEY_V])
	assert_bool(_stage.trick_panel.is_open()).is_true()
	assert_int(_driver.learner_cards().size()).is_equal(held)
	assert_bool(_under_table(get_viewport().gui_get_focus_owner())).is_false()
	await _driver.press(KEY_ENTER)
	assert_bool(_stage.trick_panel.is_open()).is_false()
	assert_int(_driver.learner_cards().size()).is_equal(held)
	assert_str(String(_stage.board.focused_card_id())).is_equal(String(focused))


func test_a_line_that_arrives_under_the_rules_waits_for_them_to_close() -> void:
	_begin(StandoutScript.QUEEN_DISCARD, Commentary.Level.FULL)
	assert_bool(await _driver.to_phase(TEACHING_LINE)).is_true()
	assert_bool(await _driver.until(_stage.talk.is_waiting)).is_true()
	var words: String = _stage.lines.text_shown
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_not_null()
	await _hammer()
	assert_object(_stage.rules_screen).is_not_null()
	assert_int(_driver.phase()).is_equal(TEACHING_LINE)
	assert_str(_stage.lines.text_shown).is_equal(words)
	assert_int(_stage.commentary()).is_equal(Commentary.Level.FULL)
	await _driver.press(KEY_ESCAPE)
	await _driver.advance_talk()
	assert_str(_stage.lines.text_shown).is_not_equal(words)


func test_the_last_trick_opened_in_the_scores_guard_keeps_the_next_hand_back() -> void:
	_begin(11, OFF, MatchLength.fixed_hands(2))
	var guard: int = 0
	while guard < 80 and _driver.phase() != RESULT_LINE and await _driver.to_input():
		guard += 1
		if _driver.phase() == LEARNER_INPUT and _driver.learner_cards().size() == 1:
			_stage.hud.min_read_seconds = 0.3
		if _driver.phase() != RESULT_LINE:
			await _driver.act()
	assert_int(_driver.phase()).is_equal(RESULT_LINE)
	assert_bool(_stage.hud.is_score_ready()).is_false()
	await _driver.press(KEY_T)
	assert_bool(_stage.trick_panel.is_open()).is_true()
	# The guard runs out under the panel.
	await _driver.seconds(0.5)
	assert_bool(_under_table(get_viewport().gui_get_focus_owner())).is_false()
	await _hammer([KEY_P, KEY_RIGHT, KEY_HOME, KEY_S, KEY_C, KEY_R])
	assert_bool(_stage.trick_panel.is_open()).is_true()
	assert_int(_driver.phase()).is_equal(RESULT_LINE)
	assert_int(_stage.session.observe().table.hand_number).is_equal(1)
	# Enter closes the panel and does no more than that.
	await _driver.press(KEY_ENTER)
	assert_bool(_stage.trick_panel.is_open()).is_false()
	assert_int(_driver.phase()).is_equal(RESULT_LINE)
	# The score has the keyboard again, and now Enter deals hand two.
	await _driver.press(KEY_ENTER)
	assert_bool(await _driver.to_phase(PASS_INPUT)).is_true()
	assert_int(_stage.session.observe().table.hand_number).is_equal(2)


func test_the_rules_opened_over_the_last_score_keep_a_new_match_back() -> void:
	_begin(11, OFF)
	assert_bool(await _driver.play_to_score()).is_true()
	assert_str(_stage.hud.advance_text).contains("Play again")
	var dealt: int = _driver.lines_before_deal
	await _driver.press(KEY_H)
	assert_object(_stage.rules_screen).is_not_null()
	await _hammer()
	_stage.hud.press_advance()
	await _driver.frames()
	assert_object(_stage.rules_screen).is_not_null()
	assert_array(_driver.results).is_empty()
	assert_int(_driver.phase()).is_equal(RESULT_LINE)
	assert_int(_driver.lines_before_deal).is_equal(dealt)
	await _driver.press(KEY_ESCAPE)
	assert_object(_stage.rules_screen).is_null()
	await _driver.press(KEY_ENTER)
	assert_int(_driver.results.size()).is_equal(1)
	assert_bool(await _driver.to_phase(PASS_INPUT)).is_true()


func test_a_restart_and_a_new_match_take_the_cover_down() -> void:
	_begin(11, OFF)
	assert_bool(await _to_second_trick()).is_true()
	_stage.show_previous_trick()
	assert_bool(_stage.trick_panel.is_open()).is_true()
	_stage.restart()
	assert_bool(_stage.trick_panel.is_open()).is_false()
	assert_bool(_stage.is_overlay_open()).is_false()
	assert_str(_stage.trick_panel.title_text()).is_empty()
	assert_bool(await _driver.to_phase(PASS_INPUT)).is_true()
	assert_str(String(_stage.board.focused_card_id())).is_not_empty()
	_stage.open_rules()
	await _driver.frames()
	var old: RulesScreen = _stage.rules_screen
	assert_object(old).is_not_null()
	var other: HandSetup = TeachingTestSupport.setup(12, OPEN, OFF)
	other.ruleset = HandTestSupport.ruleset_with(&"queen_of_spades_points", 7)
	assert_bool(_stage.begin(other).is_ok()).is_true()
	assert_object(_stage.rules_screen).is_null()
	await _driver.frames()
	assert_bool(is_instance_valid(old)).is_false()
	assert_bool(await _driver.to_phase(PASS_INPUT)).is_true()
	assert_str(String(_stage.board.focused_card_id())).is_not_empty()
	await _driver.act()
	assert_int(_driver.phase()).is_not_equal(PASS_INPUT)


func _begin(
	seed_value: int, level: Commentary.Level, length: MatchLength = MatchLength.one_hand()
) -> void:
	_stage = _driver.make()
	add_child(_stage)
	var report: SetupReport = _stage.begin(
		TeachingTestSupport.setup(seed_value, OPEN, level, length)
	)
	assert_bool(report.is_ok()).is_true()


## Plays until the learner must play a card with one trick already taken.
func _to_second_trick() -> bool:
	var guard: int = 0
	while guard < 40 and await _driver.to_input():
		guard += 1
		if _driver.phase() == LEARNER_INPUT and _stage.session.previous_trick() != null:
			return true
		await _driver.act()
	return false


func _hammer(keys: Array[Key] = KEYS) -> void:
	for key: Key in keys:
		await _driver.press(key)
		assert_bool(_under_table(get_viewport().gui_get_focus_owner())).is_false()


## True for a control of the table itself: a card, the pass button, a
## button of the score panel or the balloon.
func _under_table(control: Control) -> bool:
	if control == null:
		return false
	for part: Node in [_stage.board, _stage.hud, _stage.talk]:
		if part == control or part.is_ancestor_of(control):
			return true
	return false
