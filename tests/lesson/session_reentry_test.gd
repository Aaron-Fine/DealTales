# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Ports that call back, restart or close from inside a request.


func test_duplicate_completion_inside_lock_input_starts_one_turn() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"remark_void_holds_queen")
	harness.lines.advance()
	var table: FakeTableView = harness.table
	table.hooks["lock_input"] = func() -> void: table.report_play_animated(table.animation_step_id)
	table.finish_animation()
	assert_bool(table.hooks.is_empty()).is_true()
	assert_int(harness.lines.count(&"reason_preserve_low")).is_equal(1)
	assert_array(harness.played_ids()).contains_exactly(["JC"])
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)


func test_duplicate_advance_inside_raise_highlights_presents_one_line() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var lines: FakeLinePresenter = harness.lines
	var first_step: int = lines.current_step_id
	harness.table.hooks["raise_highlights"] = func() -> void: lines.report_advanced(first_step)
	lines.advance()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_array(lines.keys()).contains_exactly(
		["intro_objective", "reason_create_void", "remark_void_holds_queen"]
	)
	assert_array(harness.table.animations).is_empty()


func test_restart_inside_raise_highlights_never_presents_the_old_line() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"remark_void_holds_queen")
	harness.lines.advance()
	var session: LessonSession = harness.session
	harness.table.hooks["raise_highlights"] = func() -> void: session.restart()
	harness.table.finish_animation()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.lines.count(&"reason_preserve_low")).is_equal(0)
	assert_str(String(harness.lines.current.key)).is_equal("reason_create_void")
	assert_int(harness.lines.current_step_id).is_equal(session.observe().step_id)
	assert_str(String(session.observe().line_key)).is_equal("reason_create_void")
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC"])
	assert_int(session.observe().cards_in_hands).is_equal(16)


func test_restart_inside_lock_input_leaves_one_clean_run() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var initial: String = harness.session.observe().state_fingerprint
	harness.run_until_line(&"remark_void_holds_queen")
	harness.lines.advance()
	var session: LessonSession = harness.session
	harness.table.hooks["lock_input"] = func() -> void: session.restart()
	harness.table.finish_animation()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	var observation: LessonObservation = session.observe()
	assert_str(observation.state_fingerprint).is_equal(initial)
	assert_int(observation.phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_str(String(observation.line_key)).is_equal("reason_create_void")
	assert_str(String(harness.lines.current.key)).is_equal("reason_create_void")
	assert_int(harness.lines.count(&"reason_preserve_low")).is_equal(0)
	assert_int(harness.lines.count(&"reason_create_void")).is_equal(2)
	assert_int(harness.table.shown.size()).is_equal(2)
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC"])
	assert_array(harness.played_ids()).contains_exactly(["JC"])


func test_restart_inside_the_prompt_never_enables_stale_input() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"reason_preserve_low")
	harness.lines.advance()
	var session: LessonSession = harness.session
	harness.lines.hooks["present_line"] = func() -> void: session.restart()
	harness.table.finish_animation()
	assert_bool(harness.lines.hooks.is_empty()).is_true()
	assert_int(harness.table.enable_count).is_equal(0)
	assert_bool(harness.table.input_enabled).is_false()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(session.observe().cards_in_hands).is_equal(16)
	assert_bool(session.observe().input_enabled).is_false()


func test_close_inside_the_prompt_never_enables_input() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"reason_preserve_low")
	harness.lines.advance()
	var session: LessonSession = harness.session
	harness.lines.hooks["present_line"] = func() -> void: session.close()
	harness.table.finish_animation()
	assert_int(harness.table.enable_count).is_equal(0)
	assert_bool(harness.table.input_enabled).is_false()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)


func test_restart_inside_enable_input_ends_with_input_locked() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"reason_preserve_low")
	harness.lines.advance()
	var session: LessonSession = harness.session
	harness.table.hooks["enable_input"] = func() -> void: session.restart()
	harness.table.finish_animation()
	assert_bool(harness.table.input_enabled).is_false()
	assert_bool(session.observe().input_enabled).is_false()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(session.observe().cards_in_hands).is_equal(16)


func test_close_inside_lock_input_stops_the_commit_from_animating() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var session: LessonSession = harness.session
	harness.table.hooks["lock_input"] = func() -> void: session.close()
	harness.play("KC")
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_int(harness.results.size()).is_equal(0)


func test_a_replayed_pick_inside_lock_input_commits_once() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var table: FakeTableView = harness.table
	var input_step: int = table.input_step_id
	table.hooks["lock_input"] = func() -> void: table.report_card_chosen(input_step, &"5C")
	harness.play("KC")
	assert_bool(table.hooks.is_empty()).is_true()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC"])
	assert_int(harness.session.observe().cards_in_hands).is_equal(13)


func test_restart_inside_dismiss_while_finishing_emits_no_stale_result() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("5C")
	harness.run_until_line(&"result_queen_taken")
	var session: LessonSession = harness.session
	harness.lines.hooks["dismiss"] = func() -> void: session.restart()
	harness.lines.advance()
	assert_bool(harness.lines.hooks.is_empty()).is_true()
	assert_int(harness.results.size()).is_equal(0)
	assert_object(session.result()).is_null()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(session.observe().cards_in_hands).is_equal(16)
	assert_array(session.observe().cue_ids).is_empty()
	assert_str(String(harness.lines.current.key)).is_equal("reason_create_void")
	assert_int(harness.table.clear_trick_count).is_equal(0)


func test_close_inside_show_table_stops_the_start() -> void:
	var harness: LessonHarness = LessonHarness.new()
	var session: LessonSession = harness.session
	harness.table.hooks["show_table"] = func() -> void: session.close()
	harness.start(LessonTestSupport.load_fixture())
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)
	assert_array(harness.lines.lines).is_empty()


func test_a_restart_inside_a_restart_begins_one_run() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var session: LessonSession = harness.session
	harness.table.hooks["lock_input"] = func() -> void: session.restart()
	session.restart()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.lines.count(&"reason_create_void")).is_equal(2)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(harness.lines.current_step_id).is_equal(session.observe().step_id)
