# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## ADR 003: callbacks are ignored by session and step ID. A callback that
## was issued to a closed session must not reach the next session on the
## same ports.


func test_a_delayed_line_callback_is_ignored_after_port_reuse() -> void:
	var old: LessonHarness = LessonHarness.at_first_turn()
	var old_line_step: int = old.lines.current_step_id
	old.session.close()
	var fresh: LessonSession = LessonSession.new(old.table, old.lines)
	fresh.start(LessonTestSupport.load_fixture())
	assert_int(fresh.observe().step_id).is_greater(old_line_step)
	old.lines.report_advanced(old_line_step)
	assert_str(String(fresh.observe().line_key)).is_equal("intro_objective")
	old.lines.advance()
	old.lines.report_advanced(old_line_step)
	assert_str(String(fresh.observe().line_key)).is_equal("reason_create_void")
	assert_int(old.lines.count(&"remark_void_holds_queen")).is_equal(0)
	fresh.close()


func test_a_delayed_animation_callback_is_ignored_after_port_reuse() -> void:
	var old: LessonHarness = LessonHarness.at_first_turn()
	old.run_until_line(&"remark_void_holds_queen")
	old.lines.advance()
	var old_animation_step: int = old.table.animation_step_id
	old.session.close()
	var fresh: LessonSession = LessonSession.new(old.table, old.lines)
	fresh.start(LessonTestSupport.load_fixture())
	old.lines.advance()
	old.lines.advance()
	old.lines.advance()
	assert_int(fresh.observe().phase).is_equal(LessonObservation.Phase.ANIMATING)
	assert_int(old.table.animation_step_id).is_greater(old_animation_step)
	old.table.report_play_animated(old_animation_step)
	assert_int(fresh.observe().phase).is_equal(LessonObservation.Phase.ANIMATING)
	assert_int(old.lines.count(&"reason_preserve_low")).is_equal(0)
	fresh.close()


func test_a_delayed_card_callback_is_ignored_after_port_reuse() -> void:
	var old: LessonHarness = LessonHarness.at_first_turn()
	old.run()
	var old_input_step: int = old.table.input_step_id
	old.session.close()
	var fresh: LessonSession = LessonSession.new(old.table, old.lines)
	fresh.start(LessonTestSupport.load_fixture())
	var guard: int = 0
	while fresh.observe().phase != LessonObservation.Phase.LEARNER_INPUT and guard < 50:
		guard += 1
		if fresh.observe().phase == LessonObservation.Phase.ANIMATING:
			old.table.finish_animation()
		else:
			old.lines.advance()
	assert_int(old.table.input_step_id).is_greater(old_input_step)
	old.table.report_card_chosen(old_input_step, &"KC")
	assert_int(fresh.observe().phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_int(fresh.observe().cards_in_hands).is_equal(14)
	fresh.close()


func test_sessions_on_shared_ports_never_reuse_a_step_id() -> void:
	var first: LessonHarness = LessonHarness.at_first_turn()
	first.play_through("5C")
	var seen: Array[int] = first.lines.step_ids.duplicate()
	var highest: int = seen.max()
	first.session.close()
	var fresh: LessonSession = LessonSession.new(first.table, first.lines)
	fresh.start(LessonTestSupport.load_fixture())
	assert_int(first.lines.current_step_id).is_greater(highest)
	fresh.close()


func test_sharing_only_one_port_still_gives_fresh_step_ids() -> void:
	var first: LessonHarness = LessonHarness.at_first_turn()
	first.run()
	var old_input_step: int = first.table.input_step_id
	first.session.close()
	var other_lines: FakeLinePresenter = FakeLinePresenter.new()
	var fresh: LessonSession = LessonSession.new(first.table, other_lines)
	fresh.start(LessonTestSupport.load_fixture())
	assert_int(other_lines.current_step_id).is_greater(old_input_step)
	fresh.close()


func test_separate_ports_do_not_share_a_counter() -> void:
	var first: LessonHarness = LessonHarness.at_first_turn()
	first.play_through("5C")
	var second: LessonHarness = LessonHarness.at_first_turn()
	var highest: int = first.lines.step_ids.max()
	assert_int(second.lines.current_step_id).is_less(highest)
