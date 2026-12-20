# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Restart, second sessions and session isolation.


func test_restart_mid_line_restores_the_fixture_and_ignores_old_callbacks() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var initial: String = harness.session.observe().state_fingerprint
	harness.run_until_line(&"reason_preserve_low")
	var old_step: int = harness.lines.current_step_id
	harness.session.restart()

	var observation: LessonObservation = harness.session.observe()
	assert_str(observation.state_fingerprint).is_equal(initial)
	assert_int(observation.phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_int(observation.active_seat).is_equal(Hearts.Seat.WILLIAM)
	assert_str(String(observation.line_key)).is_equal("reason_create_void")
	assert_array(observation.cue_ids).is_empty()
	assert_int(observation.step_id).is_greater(old_step)
	assert_int(harness.table.shown.size()).is_equal(2)
	assert_array(harness.table.trick_cards).is_empty()
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC"])

	harness.lines.report_advanced(old_step)
	harness.table.report_play_animated(old_step)
	harness.table.report_card_chosen(old_step, &"5C")
	assert_str(harness.session.observe().state_fingerprint).is_equal(initial)
	assert_str(String(harness.session.observe().line_key)).is_equal("reason_create_void")


func test_restart_permits_the_other_choice() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var first: LessonResult = harness.play_through("5C")
	harness.session.restart()
	var second: LessonResult = harness.play_through("KC")
	assert_int(harness.results.size()).is_equal(2)
	assert_array(first.score_deltas).contains_exactly([13, 0, 0, 0])
	assert_array(second.score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(first.queen_recipient).is_equal(Hearts.Seat.WILLIAM)
	assert_int(second.queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_array(first.score_deltas).contains_exactly([13, 0, 0, 0])


func test_restart_gives_a_fresh_cue_ledger() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var first: LessonResult = harness.play_through("5C")
	assert_int(harness.session.observe().cue_ids.size()).is_equal(1)
	harness.session.restart()
	assert_array(harness.session.observe().cue_ids).is_empty()
	assert_array(harness.session.observe().scores).contains_exactly([0, 0, 0, 0])
	assert_object(harness.session.result()).is_null()
	var second: LessonResult = harness.play_through("5C")
	assert_int(second.cue_ids.size()).is_equal(1)
	assert_int(first.cue_ids.size()).is_equal(1)


func test_restart_during_an_animation_drops_the_old_animation_callback() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("KC")
	var old_animation_step: int = harness.table.animation_step_id
	var animations_before: int = harness.table.animations.size()
	harness.session.restart()
	harness.table.report_play_animated(old_animation_step)
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.phase).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_array(observation.trick).is_empty()
	assert_int(observation.cards_in_hands).is_equal(16)
	assert_int(harness.table.animations.size()).is_equal(animations_before)
	assert_bool(harness.table.input_enabled).is_false()


func test_restart_during_the_learner_turn_locks_input_first() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var old_input_step: int = harness.table.input_step_id
	harness.play("4S")
	harness.session.restart()
	assert_bool(harness.table.input_enabled).is_false()
	harness.table.report_card_chosen(old_input_step, &"KC")
	assert_int(harness.session.observe().cards_in_hands).is_equal(16)
	assert_int(harness.session.observe().refusal_count).is_equal(0)


func test_restart_before_start_does_nothing() -> void:
	var harness: LessonHarness = LessonHarness.new()
	harness.session.restart()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.IDLE)
	assert_array(harness.table.calls).is_empty()
	assert_array(harness.lines.calls).is_empty()


func test_second_session_has_a_fresh_cue_ledger() -> void:
	var first: LessonHarness = LessonHarness.at_first_turn()
	var first_result: LessonResult = first.play_through("5C")
	var second: LessonHarness = LessonHarness.at_first_turn()
	assert_array(second.session.observe().cue_ids).is_empty()
	var second_result: LessonResult = second.play_through("KC")
	assert_int(first_result.cue_ids.size()).is_equal(1)
	assert_int(second_result.cue_ids.size()).is_equal(1)
	assert_int(first.results.size()).is_equal(1)
	assert_int(second.results.size()).is_equal(1)
	assert_int(second_result.queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_int(first_result.queen_recipient).is_equal(Hearts.Seat.WILLIAM)


func test_two_sessions_share_no_state() -> void:
	var first: LessonHarness = LessonHarness.at_first_turn()
	var second: LessonHarness = LessonHarness.at_first_turn()
	first.run()
	var untouched: String = second.session.observe().state_fingerprint
	first.play("KC")
	first.run()
	assert_str(second.session.observe().state_fingerprint).is_equal(untouched)
	assert_int(second.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_array(second.table.animations).is_empty()
	second.play_through("5C")
	assert_array(first.results[0].score_deltas).contains_exactly([0, 0, 13, 0])
	assert_array(second.results[0].score_deltas).contains_exactly([13, 0, 0, 0])


func test_a_second_session_on_the_same_ports_after_close() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.play_through("5C")
	harness.session.close()
	var again: LessonSession = LessonSession.new(harness.table, harness.lines)
	var again_results: Array[LessonResult] = []
	again.finished.connect(func(result: LessonResult) -> void: again_results.append(result))
	assert_bool(again.start(LessonTestSupport.load_fixture()).is_ok()).is_true()
	assert_array(again.observe().cue_ids).is_empty()
	var guard: int = 0
	while again.observe().phase != LessonObservation.Phase.FINISHED and guard < 100:
		guard += 1
		match again.observe().phase:
			LessonObservation.Phase.LEARNER_INPUT:
				harness.table.choose("KC")
			LessonObservation.Phase.ANIMATING:
				harness.table.finish_animation()
			_:
				harness.lines.advance()
	assert_int(again_results.size()).is_equal(1)
	assert_int(again_results[0].cue_ids.size()).is_equal(1)
	assert_int(again_results[0].queen_recipient).is_equal(Hearts.Seat.LEARNER)
	assert_int(harness.results.size()).is_equal(1)
	assert_int(harness.session.observe().phase).is_equal(LessonObservation.Phase.CLOSED)


func test_close_mid_lesson_releases_the_ports_and_ignores_callbacks() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.session.close()
	assert_bool(harness.table.input_enabled).is_false()
	assert_object(harness.lines.current).is_null()
	assert_array(harness.table.highlights).is_empty()
	harness.play("KC")
	harness.lines.advance()
	harness.session.restart()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.CLOSED)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_int(harness.results.size()).is_equal(0)
