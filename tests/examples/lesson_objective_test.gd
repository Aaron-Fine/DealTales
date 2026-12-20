# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson scene states the objective of Hearts before anyone plays,
## keeps a reminder in view and says who bears the points. Real table, real
## balloon, real key events.

const OBJECTIVE: String = (
	"In Hearts, points are bad. Every heart you take costs 1 and the queen of spades costs 13. "
	+ "Lowest score wins, so try not to win a trick that holds them."
)
const OBJECTIVE_SEVEN: String = (
	"In Hearts, points are bad. Every heart you take costs 1 and the queen of spades costs 7. "
	+ "Lowest score wins, so try not to win a trick that holds them."
)
const REMINDER: String = "Lowest score wins. Hearts cost 1, the queen of spades costs 13."
const REMINDER_SEVEN: String = "Lowest score wins. Hearts cost 1, the queen of spades costs 7."
const WILLIAM_PLAN: String = (
	"I’d normally lead my last club so I could throw a heart away next time " + "clubs come around."
)
const AGAINST: String = "Points count against whoever takes them."

var _driver: ExampleDriver
var _stage: LessonStage


func before_test() -> void:
	_driver = ExampleDriver.new(get_tree())


func after_test() -> void:
	if is_instance_valid(_stage):
		_stage.free()
	_stage = null
	await _driver.frames()


func test_the_table_states_the_objective_before_william_speaks() -> void:
	_start()
	assert_str(_stage.balloon.speaker_text()).is_equal("Table")
	assert_str(_stage.balloon.line_text()).is_equal(OBJECTIVE)
	assert_bool(_stage.balloon.is_waiting()).is_true()
	assert_array(_highlights()).contains_exactly(["KH", "5H", "8H", "QS", "2H"])
	assert_bool(_stage.board.is_input_enabled()).is_false()
	assert_array(_stage.board.trick_card_ids()).is_empty()
	await _driver.press(KEY_SPACE)
	assert_str(_stage.balloon.speaker_text()).is_equal("William")
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_array(_stage.board.trick_card_ids()).is_empty()


func test_one_press_on_the_objective_does_not_also_skip_william() -> void:
	_start()
	await _driver.key_down(KEY_ENTER)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	await _driver.key_up(KEY_ENTER)
	await _driver.frames(4)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_int(_stage.session.observe().cards_in_hands).is_equal(16)


func test_the_goal_reminder_is_in_view_while_the_learner_decides() -> void:
	_start()
	assert_str(_stage.goal_text()).is_equal(REMINDER)
	await _driver.advance_to_input(_stage)
	assert_bool(_stage.board.is_input_enabled()).is_true()
	assert_str(_stage.goal_text()).is_equal(REMINDER)
	var goal: Label = _stage.find_child("GoalReminder", true, false) as Label
	assert_bool(goal.is_visible_in_tree()).is_true()
	# It stays on the 1280 by 720 screen and clear of the key hints.
	var box: Rect2 = goal.get_global_rect()
	assert_bool(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(box)).is_true()
	for other: Node in _stage.find_children("*", "Label", true, false):
		var label: Label = other as Label
		if label == goal or not label.is_visible_in_tree() or label.text.is_empty():
			continue
		(
			assert_bool(box.intersects(label.get_global_rect()))
			. override_failure_message("the goal reminder overlaps '%s'" % label.text)
			. is_false()
		)
	for card_id: StringName in _stage.board.hand_card_ids(Hearts.Seat.WILLIAM):
		assert_bool(box.intersects(_stage.board.card_node(card_id).get_global_rect())).is_false()


func test_restart_goes_straight_to_william_and_keeps_the_reminder() -> void:
	_start()
	await _driver.play_through(_stage, "KC")
	assert_bool(_stage.is_result_shown()).is_true()
	await _driver.press(KEY_R)
	assert_str(_stage.balloon.line_text()).is_equal(WILLIAM_PLAN)
	assert_array(_highlights()).contains_exactly(["JC"])
	assert_str(_stage.goal_text()).is_equal(REMINDER)


func test_a_queen_worth_seven_reads_seven_in_the_line_the_reminder_and_the_result() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.queen_of_spades_points = 7
	_start(fixture)
	assert_str(_stage.balloon.line_text()).is_equal(OBJECTIVE_SEVEN)
	assert_str(_stage.goal_text()).is_equal(REMINDER_SEVEN)
	await _driver.advance_to_input(_stage)
	await _driver.focus_card(_stage, "KC")
	await _driver.press(KEY_ENTER)
	assert_bool(await _waiting_in(LessonObservation.Phase.NPC_LINE)).is_true()
	await _driver.press(KEY_SPACE)
	assert_bool(await _waiting_in(LessonObservation.Phase.RESULT_LINE)).is_true()
	assert_int(_stage.session.observe().phase).is_equal(LessonObservation.Phase.RESULT_LINE)
	assert_str(_stage.balloon.footer_text()).is_equal(
		(
			"You take the trick. The king of clubs was the highest club. "
			+ "The queen of spades adds 7 points. "
			+ AGAINST
		)
	)
	# The longer explanation wraps. The balloon grows upward, not off screen.
	# It comes to rest on its lower edge once the short slide is over.
	var settled: bool = await _driver.until(
		func() -> bool: return is_equal_approx(_stage.balloon.get_global_rect().end.y, 716.0)
	)
	assert_bool(settled).is_true()
	var box: Rect2 = _stage.balloon.get_global_rect()
	assert_float(box.position.y).is_greater_equal(540.0)
	await _driver.press(KEY_SPACE)
	assert_bool(_stage.is_result_shown()).is_true()
	(
		assert_bool(_stage.result_text().contains("The queen of spades adds 7 points. " + AGAINST))
		. is_true()
	)
	assert_str(_stage.goal_text()).is_equal(REMINDER_SEVEN)


func test_both_routes_say_points_count_against_the_taker() -> void:
	for card_id: String in ["5C", "KC"]:
		_start()
		await _driver.play_through(_stage, card_id)
		assert_bool(_stage.is_result_shown()).is_true()
		(
			assert_bool(
				_stage.result_text().contains("The queen of spades adds 13 points. " + AGAINST)
			)
			. is_true()
		)
		_stage.free()
		await _driver.frames()


func test_the_objective_falls_back_to_rule_text_when_nobody_authored_it() -> void:
	_start()
	var empty: DialogueResource = (
		DialogueManager.create_resource_from_text("~ unused\nTable: Unused.\n=> END\n")
		as DialogueResource
	)
	var presenter: BalloonLinePresenter = BalloonLinePresenter.new(_stage.balloon, empty)
	var line: LessonLine = LessonLine.new(
		LessonLine.INTRO_OBJECTIVE, Hearts.Speaker.TABLE, true, [] as Array[PlayingCard]
	)
	line.with_points(1, 13)
	line.rule_text = HeartsRuleText.objective_text(1, 13)
	presenter.present_line(1, line)
	assert_str(_stage.balloon.line_text()).is_equal(
		"Lowest score wins. Each heart costs 1 point. The queen of spades costs 13 points."
	)


func _start(fixture: HeartsFixture = null) -> void:
	_stage = ExampleDriver.make_stage(0.0, 0.0)
	add_child(_stage)
	var report: SetupReport = _stage.begin(fixture)
	assert_bool(report.is_ok()).is_true()


## Waits for a line of the given phase to be on screen and ready.
func _waiting_in(phase: LessonObservation.Phase) -> bool:
	return await _driver.until(
		func() -> bool:
			return _stage.session.observe().phase == phase and _stage.balloon.is_waiting()
	)


func _highlights() -> Array[String]:
	var texts: Array[String] = []
	for card_id: StringName in _stage.board.highlighted_ids():
		texts.append(String(card_id))
	return texts
