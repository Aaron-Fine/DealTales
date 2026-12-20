# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson states the objective of Hearts once, before anyone plays.

const OBJECTIVE: String = "intro_objective"


func test_the_objective_comes_before_william_and_waits() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.phase).is_equal(LessonObservation.Phase.INTRO_LINE)
	assert_str(String(observation.line_key)).is_equal(OBJECTIVE)
	assert_int(observation.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_bool(observation.has_active_seat).is_false()
	assert_bool(observation.input_enabled).is_false()
	assert_array(harness.lines.keys()).contains_exactly([OBJECTIVE])
	var line: LessonLine = harness.lines.current
	assert_bool(line.awaits_advance).is_true()
	assert_array(harness.table.animations).is_empty()
	assert_int(observation.cards_in_hands).is_equal(16)
	# One advance, and William speaks.
	harness.lines.advance()
	assert_array(harness.lines.keys()).contains_exactly([OBJECTIVE, "reason_create_void"])
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_array(harness.table.animations).is_empty()


func test_the_objective_carries_the_points_of_the_ruleset_in_play() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var line: LessonLine = harness.lines.current
	assert_bool(line.has_points).is_true()
	assert_int(line.heart_points).is_equal(1)
	assert_int(line.queen_points).is_equal(13)
	assert_str(line.rule_text).is_equal(
		"Lowest score wins. Each heart costs 1 point. The queen of spades costs 13 points."
	)
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.queen_of_spades_points = 7
	fixture.ruleset.heart_points = 2
	var changed: LessonHarness = LessonHarness.started(fixture)
	# Editing the source after the start reaches nothing.
	fixture.ruleset.queen_of_spades_points = 99
	var other: LessonLine = changed.lines.current
	assert_int(other.heart_points).is_equal(2)
	assert_int(other.queen_points).is_equal(7)
	assert_str(other.rule_text).is_equal(
		"Lowest score wins. Each heart costs 2 points. The queen of spades costs 7 points."
	)
	assert_int(line.queen_points).is_equal(13)


func test_the_objective_raises_every_penalty_card_in_view_then_clears() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var wanted: Array[String] = ["KH", "5H", "8H", "QS", "2H"]
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(wanted)
	assert_array(LessonTestSupport.ids(harness.session.observe().highlights)).contains_exactly(
		wanted
	)
	assert_array(LessonTestSupport.ids(harness.lines.current.cards)).contains_exactly(wanted)
	harness.table.calls.clear()
	harness.lines.advance()
	assert_int(harness.table.calls.find("clear_highlights")).is_equal(0)
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC"])


func test_the_raised_cards_follow_the_hands_not_a_list() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KS"],
		["3C", "9C", "8D", "AH"],
		["5C", "KC", "4S", "8S"],
		["QS", "AD", "6D", "2D"]
	)
	var harness: LessonHarness = LessonHarness.started(fixture)
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["AH", "QS"])


func test_only_cards_in_the_permitted_view_are_raised() -> void:
	var state: HeartsState = HeartsSetup.validate(LessonTestSupport.load_fixture()).initial_state
	var rules: HeartsRulesSnapshot = HeartsSetup.validate(LessonTestSupport.load_fixture()).rules
	var seats: Array[TableSeatView] = []
	for seat: Hearts.Seat in Hearts.seats():
		seats.append(TableSeatView.new(seat, Hearts.is_learner(seat), state.hand(seat)))
	var concealed: TableSnapshot = TableSnapshot.new(
		state.fixture_id, seats, state.trick(), state.leader, state.scores()
	)
	assert_array(LessonTestSupport.ids(concealed.penalty_cards(rules))).contains_exactly(["8H"])
	var open: TableSnapshot = TableSnapshot.open_view(state)
	assert_array(LessonTestSupport.ids(open.penalty_cards(rules))).contains_exactly(
		["KH", "5H", "8H", "QS", "2H"]
	)


func test_a_card_worth_nothing_is_not_raised() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.ruleset.heart_points = 0
	var harness: LessonHarness = LessonHarness.started(fixture)
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["QS"])


func test_restart_does_not_repeat_the_objective() -> void:
	var harness: LessonHarness = LessonHarness.started()
	harness.play_through("KC")
	harness.session.restart()
	assert_int(harness.lines.count(&"intro_objective")).is_equal(1)
	assert_str(String(harness.session.observe().line_key)).is_equal("reason_create_void")
	var result: LessonResult = harness.play_through("5C")
	assert_int(harness.lines.count(&"intro_objective")).is_equal(1)
	assert_array(result.score_deltas).contains_exactly([13, 0, 0, 0])
	harness.session.restart()
	assert_int(harness.lines.count(&"intro_objective")).is_equal(1)


func test_restart_before_the_objective_was_read_shows_it_again() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var first_step: int = harness.lines.current_step_id
	harness.session.restart()
	assert_int(harness.lines.count(&"intro_objective")).is_equal(2)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.INTRO_LINE)
	# The answer to the first showing is stale.
	harness.lines.advanced.emit(first_step)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.INTRO_LINE)
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)


func test_a_new_session_states_the_objective_again() -> void:
	var first: LessonHarness = LessonHarness.started()
	first.play_through("KC")
	first.session.close()
	var second: LessonSession = LessonSession.new(first.table, first.lines)
	second.start(LessonTestSupport.load_fixture())
	assert_int(first.lines.count(&"intro_objective")).is_equal(2)
	assert_int(second.observe().phase).is_equal(LessonObservation.Phase.INTRO_LINE)
	second.close()


func test_duplicate_and_stale_advances_move_on_once() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var step_id: int = harness.lines.current_step_id
	harness.lines.advanced.emit(step_id - 1)
	harness.table.report_play_animated(step_id)
	harness.table.report_card_chosen(step_id, &"KC")
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.INTRO_LINE)
	assert_int(harness.session.observe().cards_in_hands).is_equal(16)
	harness.lines.advanced.emit(step_id)
	harness.lines.advanced.emit(step_id)
	harness.lines.advanced.emit(step_id)
	assert_array(harness.lines.keys()).contains_exactly([OBJECTIVE, "reason_create_void"])
	assert_array(harness.table.animations).is_empty()


func test_a_presenter_that_answers_at_once_still_plays_one_run() -> void:
	var harness: LessonHarness = LessonHarness.new()
	harness.lines.answers_at_once = true
	harness.table.answers_at_once = true
	harness.start(LessonTestSupport.load_fixture())
	assert_int(harness.lines.count(&"intro_objective")).is_equal(1)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])


func test_restart_inside_the_objective_highlights_presents_one_fresh_objective() -> void:
	var harness: LessonHarness = LessonHarness.new()
	harness.table.hooks["raise_highlights"] = harness.session.restart
	harness.start(LessonTestSupport.load_fixture())
	assert_int(harness.lines.count(&"intro_objective")).is_equal(1)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.INTRO_LINE)
	assert_int(harness.lines.current_step_id).is_equal(harness.session.observe().step_id)


func test_close_during_the_objective_is_final() -> void:
	var harness: LessonHarness = LessonHarness.started()
	var step_id: int = harness.lines.current_step_id
	harness.session.close()
	harness.lines.advanced.emit(step_id)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)
	assert_array(harness.lines.keys()).contains_exactly([OBJECTIVE])
	assert_array(harness.table.highlights).is_empty()


func test_close_inside_the_advance_stops_before_william() -> void:
	var harness: LessonHarness = LessonHarness.started()
	harness.table.hooks["clear_highlights"] = harness.session.close
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)
	assert_int(harness.lines.count(&"reason_create_void")).is_equal(0)


func test_a_fixture_that_does_not_teach_the_objective_skips_it() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.concept_ids = [&"hearts.follow_suit"]
	var harness: LessonHarness = LessonHarness.started(fixture)
	assert_str(String(harness.session.observe().line_key)).is_equal("reason_create_void")


func test_the_shipped_fixture_lists_the_objective_concept() -> void:
	assert_bool(LessonTestSupport.load_fixture().concept_ids.has(&"hearts.objective")).is_true()


func test_goal_reminder_reads_the_given_values() -> void:
	assert_str(HeartsRuleText.goal_reminder(1, 13)).is_equal(
		"Lowest score wins. Hearts cost 1, the queen of spades costs 13."
	)
	assert_str(HeartsRuleText.goal_reminder(2, 7)).is_equal(
		"Lowest score wins. Hearts cost 2, the queen of spades costs 7."
	)


func test_the_result_says_points_count_against_the_taker_on_both_routes() -> void:
	for card_id: String in ["5C", "KC"]:
		var harness: LessonHarness = LessonHarness.started()
		harness.play_through(card_id)
		var line: LessonLine = harness.lines.find(&"result_queen_taken")
		assert_bool(line.rule_text.ends_with("Points count against whoever takes them.")).is_true()
