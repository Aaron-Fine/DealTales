# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## P05, P06 and P08: learner input, refusals and repeated callbacks.


func test_refusing_four_of_spades_explains_and_changes_no_state() -> void:
	_assert_refusal("4S")


func test_refusing_eight_of_hearts_explains_and_changes_no_state() -> void:
	_assert_refusal("8H")


func test_an_illegal_attempt_never_forfeits_the_turn() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("4S")
	harness.play("8H")
	harness.play("4S")
	assert_int(harness.lines.count(&"refusal_must_follow")).is_equal(3)
	assert_int(harness.session.observe().refusal_count).is_equal(3)
	harness.play("KC")
	harness.run()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "QS"])
	assert_array(harness.results[0].score_deltas).contains_exactly([0, 0, 13, 0])


func test_table_receives_the_same_evaluation_the_commit_uses() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var offered: Array[RuleResult] = harness.table.options
	var observed: Array[RuleResult] = harness.session.observe().options
	assert_array(LessonTestSupport.allowed_ids(offered)).contains_exactly(["5C", "KC"])
	assert_array(LessonTestSupport.rejected_ids(offered)).contains_exactly(["4S", "8H"])
	assert_array(LessonTestSupport.allowed_ids(observed)).contains_exactly(
		LessonTestSupport.allowed_ids(offered)
	)
	assert_array(LessonTestSupport.ids(harness.session.observe().legal_cards)).contains_exactly(
		["5C", "KC"]
	)
	var texts: Array[String] = []
	for option: RuleResult in offered:
		texts.append(HeartsRuleText.card_description(option))
	(
		assert_array(texts)
		. contains_exactly(
			[
				"Five of clubs. Can play. Follows clubs.",
				"King of clubs. Can play. Follows clubs.",
				"Four of spades. Cannot play. Follow clubs.",
				"Eight of hearts. Cannot play. Follow clubs.",
			]
		)
	)


func test_both_clubs_are_playable() -> void:
	for card_id: String in ["5C", "KC"]:
		var harness: LessonHarness = LessonHarness.at_first_turn()
		harness.run()
		harness.play(card_id)
		assert_int(harness.phase()).is_equal(LessonObservation.Phase.ANIMATING)
		assert_str(harness.played_ids()[2]).is_equal(card_id)
		assert_bool(harness.table.input_enabled).is_false()
		assert_object(harness.lines.current).is_null()


func test_one_advance_cannot_also_play_a_learner_card() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"reason_preserve_low")
	var emily_step: int = harness.lines.current_step_id
	harness.lines.advance()
	harness.table.finish_animation()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	var snapshot: String = harness.session.observe().state_fingerprint

	harness.lines.report_advanced(emily_step)
	harness.table.report_card_chosen(emily_step, &"5C")
	harness.lines.advance()
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_str(harness.session.observe().state_fingerprint).is_equal(snapshot)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_bool(harness.table.input_enabled).is_true()


func test_a_card_chosen_during_an_npc_line_is_ignored() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var snapshot: String = harness.session.observe().state_fingerprint
	harness.table.report_card_chosen(harness.lines.current_step_id, &"5C")
	harness.table.report_card_chosen(harness.lines.current_step_id, &"JC")
	assert_str(harness.session.observe().state_fingerprint).is_equal(snapshot)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)
	assert_array(harness.table.animations).is_empty()


func test_double_click_commits_once() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("KC")
	harness.play("KC")
	harness.play("5C")
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC"])
	harness.run()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "QS"])
	assert_int(harness.results.size()).is_equal(1)


func test_double_advance_commits_once() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.lines.advance()
	var remark_step: int = harness.lines.current_step_id
	harness.lines.report_advanced(remark_step)
	harness.lines.report_advanced(remark_step)
	harness.lines.report_advanced(remark_step)
	assert_array(harness.played_ids()).contains_exactly(["JC"])
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.ANIMATING)


func test_duplicate_animation_callbacks_start_one_turn() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run_until_line(&"remark_void_holds_queen")
	harness.lines.advance()
	var animation_step: int = harness.table.animation_step_id
	harness.table.report_play_animated(animation_step)
	harness.table.report_play_animated(animation_step)
	harness.table.report_play_animated(animation_step)
	assert_int(harness.lines.count(&"reason_preserve_low")).is_equal(1)
	assert_array(harness.played_ids()).contains_exactly(["JC"])


func test_skipping_the_result_line_twice_gives_one_result_and_one_cue() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("5C")
	harness.run_until_line(&"result_queen_taken")
	var result_step: int = harness.lines.current_step_id
	harness.lines.report_advanced(result_step)
	harness.lines.report_advanced(result_step)
	harness.table.finish_animation()
	harness.table.choose("KC")
	assert_int(harness.results.size()).is_equal(1)
	assert_int(harness.results[0].cue_ids.size()).is_equal(1)
	assert_int(harness.lines.count(&"result_queen_taken")).is_equal(1)
	assert_int(harness.table.clear_trick_count).is_equal(1)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "5C", "QS"])


func test_stale_and_future_step_ids_are_ignored() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var current: int = harness.lines.current_step_id
	harness.lines.report_advanced(current - 1)
	harness.lines.report_advanced(current + 1)
	harness.lines.report_advanced(-1)
	harness.table.report_play_animated(current)
	assert_array(harness.lines.keys()).contains_exactly(["intro_objective", "reason_create_void"])
	assert_int(harness.session.observe().step_id).is_equal(current)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.NPC_LINE)


func test_r04_invalid_adapter_card_id_does_not_advance_play() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var snapshot: String = harness.session.observe().state_fingerprint
	var line_count: int = harness.lines.lines.size()
	harness.play("ZZ")
	harness.play("")
	harness.play("9C")
	harness.play("QS")
	assert_str(harness.session.observe().state_fingerprint).is_equal(snapshot)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_int(harness.lines.lines.size()).is_equal(line_count)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_bool(harness.table.input_enabled).is_true()
	harness.play("5C")
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "5C"])


func test_step_ids_only_increase() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.play_through("5C")
	var previous: int = 0
	for step_id: int in harness.lines.step_ids:
		assert_int(step_id).is_greater(previous)
		previous = step_id


func _assert_refusal(card_id: String) -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var observed: LessonObservation = harness.session.observe()
	var snapshot: String = observed.state_fingerprint
	var step_id: int = observed.step_id
	harness.play(card_id)

	var later: LessonObservation = harness.session.observe()
	assert_str(later.state_fingerprint).is_equal(snapshot)
	assert_int(later.phase).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_int(later.active_seat).is_equal(Hearts.Seat.LEARNER)
	assert_int(later.step_id).is_equal(step_id)
	assert_bool(later.input_enabled).is_true()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_array(later.scores).contains_exactly([0, 0, 0, 0])
	assert_int(later.cards_in_hands).is_equal(14)

	var refusal: LessonLine = harness.lines.current
	assert_str(String(refusal.key)).is_equal("refusal_must_follow")
	assert_int(refusal.speaker).is_equal(Hearts.Speaker.TABLE)
	assert_bool(refusal.awaits_advance).is_false()
	assert_str(String(refusal.card.id)).is_equal(card_id)
	assert_int(refusal.rule_result.reason).is_equal(Hearts.RuleReason.MUST_FOLLOW)
	assert_str(refusal.rule_text).is_equal("Clubs were led. Play one of your clubs.")
	assert_array(LessonTestSupport.ids(refusal.cards)).contains_exactly(["5C", "KC"])
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["5C", "KC"])
	assert_int(harness.table.enable_count).is_equal(1)
