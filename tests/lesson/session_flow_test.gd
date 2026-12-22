# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The lesson from William's lead to the result, against fake ports.


func test_npc_lines_match_the_recorded_reasons() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.play_through("KC")
	var william: LessonLine = harness.lines.find(&"reason_create_void")
	assert_int(william.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_int(william.decision.reason).is_equal(Hearts.StrategyReason.CREATE_VOID)
	assert_str(String(william.card.id)).is_equal("JC")
	assert_bool(william.awaits_advance).is_true()
	var emily: LessonLine = harness.lines.find(&"reason_preserve_low")
	assert_int(emily.speaker).is_equal(Hearts.Speaker.EMILY)
	assert_int(emily.decision.reason).is_equal(Hearts.StrategyReason.PRESERVE_LOW)
	assert_str(String(emily.card.id)).is_equal("9C")
	var james: LessonLine = harness.lines.find(&"reason_discard_queen")
	assert_int(james.speaker).is_equal(Hearts.Speaker.JAMES)
	assert_int(james.decision.reason).is_equal(Hearts.StrategyReason.DISCARD_QUEEN)
	assert_str(String(james.card.id)).is_equal("QS")
	assert_str(james.rule_text).is_equal("Queen of spades. Can play. No clubs in hand.")


func test_one_cue_four_captured_cards_and_twelve_left_in_hands() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var result: LessonResult = harness.play_through("5C")
	var observation: LessonObservation = harness.session.observe()
	assert_int(observation.phase).is_equal(LessonObservation.Phase.FINISHED)
	assert_int(observation.cards_in_hands).is_equal(12)
	assert_int(observation.cards_captured).is_equal(4)
	assert_array(observation.scores).contains_exactly([13, 0, 0, 0])
	assert_int(result.cues.size()).is_equal(1)
	var cue: NarrativeCue = result.cues[0]
	assert_str(String(cue.kind)).is_equal("queen_taken")
	assert_int(cue.recipient).is_equal(Hearts.Seat.WILLIAM)
	assert_int(cue.penalty).is_equal(13)
	assert_str(String(cue.trick_id)).is_equal("hearts.last_club/trick1")
	assert_str(String(cue.id)).is_equal("hearts.last_club/trick1/queen_taken")
	assert_array(result.cue_ids).contains_exactly([cue.id])


func test_result_line_depends_on_the_recipient() -> void:
	var five: LessonHarness = LessonHarness.at_first_turn()
	five.play_through("5C")
	var william_took_it: LessonLine = five.lines.find(&"result_queen_taken")
	assert_int(william_took_it.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_bool(william_took_it.has_seat).is_true()
	assert_int(william_took_it.seat).is_equal(Hearts.Seat.WILLIAM)
	assert_int(william_took_it.trick_result.points).is_equal(13)
	assert_str(william_took_it.rule_text).is_equal(
		(
			"The jack of clubs was the highest club. The queen of spades adds 13 points."
			+ " Points count against whoever takes them."
		)
	)

	var king: LessonHarness = LessonHarness.at_first_turn()
	king.play_through("KC")
	var learner_took_it: LessonLine = king.lines.find(&"result_queen_taken")
	assert_int(learner_took_it.speaker).is_equal(Hearts.Speaker.WILLIAM)
	assert_int(learner_took_it.seat).is_equal(Hearts.Seat.LEARNER)
	assert_str(learner_took_it.rule_text).is_equal(
		(
			"The king of clubs was the highest club. The queen of spades adds 13 points."
			+ " Points count against whoever takes them."
		)
	)
	assert_int(king.lines.count(&"result_queen_taken")).is_equal(1)


func test_highlights_follow_each_line_and_clear_before_the_card_moves() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC"])
	harness.lines.advance()
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["JC", "QS"])
	harness.lines.advance()
	assert_array(harness.table.highlights).is_empty()
	harness.table.finish_animation()
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(
		["JC", "3C", "9C"]
	)
	harness.run()
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["5C", "KC"])
	harness.play("KC")
	assert_array(harness.table.highlights).is_empty()
	harness.run_until_line(&"reason_discard_queen")
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["QS"])
	harness.run_until_line(&"result_queen_taken")
	assert_array(LessonTestSupport.ids(harness.table.highlights)).contains_exactly(["KC", "QS"])
	harness.run()
	assert_array(harness.table.highlights).is_empty()


func test_table_trick_clears_after_the_result_line() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	harness.play("5C")
	harness.run_until_line(&"result_queen_taken")
	assert_int(harness.table.clear_trick_count).is_equal(0)
	assert_int(harness.results.size()).is_equal(0)
	assert_array(LessonTestSupport.play_ids(harness.session.observe().trick)).contains_exactly(
		["JC", "9C", "5C", "QS"]
	)
	harness.lines.advance()
	assert_int(harness.table.clear_trick_count).is_equal(1)
	assert_int(harness.results.size()).is_equal(1)
	assert_object(harness.lines.current).is_null()
	assert_bool(harness.table.input_enabled).is_false()
	assert_object(harness.session.result()).is_same(harness.results[0])
