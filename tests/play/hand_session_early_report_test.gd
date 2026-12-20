# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## A report that arrives before its request is open is dropped, even when
## it carries the step ID the request is about to use. Each test sends one
## from inside an earlier port call of the same step and checks that the
## session still waits for the real answer.

const LEARNER: Hearts.Seat = Hearts.Seat.LEARNER


## Runs [param action] inside the presenter the next time a line with the
## given key is presented, and never otherwise.
func _on_line(harness: HandHarness, key: StringName, action: Callable) -> void:
	harness.lines.hooks["present_line"] = func() -> void:
		if harness.lines.current.key == key:
			action.call()
		else:
			_on_line(harness, key, action)


## Sends a legal card from inside the presenter at the learner's first
## prompt to play.
func _on_prompt(harness: HandHarness, plays_at_prompt: Array[int]) -> void:
	harness.lines.hooks["present_line"] = func() -> void:
		var line: LessonLine = harness.lines.current
		if not String(line.key).begins_with("prompt_") or line.key == LessonLine.PROMPT_PASS:
			_on_prompt(harness, plays_at_prompt)
			return
		plays_at_prompt[0] = harness.table.animations.size()
		harness.table.report_card_chosen(harness.lines.current_step_id, line.cards[0].id)


func _reference_digest(seed_value: int) -> String:
	return HandHarness.started(HandTestSupport.seeded(seed_value)).digest()


func test_a_pass_sent_while_the_prompt_is_presented_is_dropped() -> void:
	var harness: HandHarness = HandHarness.new()
	var sent: Array[int] = [0]
	_on_line(
		harness,
		LessonLine.PROMPT_PASS,
		func() -> void:
			var ids: Array[StringName] = []
			for card: PlayingCard in harness.lines.current.pass_request.cards.slice(0, 3):
				ids.append(card.id)
			harness.table.report_pass_chosen(harness.lines.current_step_id, ids)
			sent[0] += 1
	)
	harness.session.start(HandTestSupport.seeded(7))
	assert_int(sent[0]).is_equal(1)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.table.count("animate_pass")).is_equal(0)
	assert_str(harness.digest()).is_equal(_reference_digest(7))
	assert_int(harness.table.pass_step_id).is_equal(harness.lines.current_step_id)
	harness.act()
	assert_int(harness.table.count("animate_pass")).is_equal(1)


func test_a_pass_sent_while_highlights_are_raised_is_dropped() -> void:
	var harness: HandHarness = HandHarness.new()
	var deal: HeartsDeal = DealTestSupport.seed_deal(7)
	harness.table.hooks["raise_highlights"] = func() -> void:
		var ids: Array[StringName] = []
		for card: PlayingCard in deal.hand(LEARNER).slice(0, 3):
			ids.append(card.id)
		harness.table.report_pass_chosen(harness.table.highest_step_id(), ids)
	harness.session.start(
		HandSetup.from_deal(HandTestSupport.standard_ruleset(), deal, Hearts.Visibility.OPEN)
	)
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_INPUT)
	assert_int(harness.table.count("animate_pass")).is_equal(0)
	assert_bool(harness.session.observe().input_enabled).is_true()


func test_a_card_sent_while_the_prompt_is_presented_is_dropped() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var plays_at_prompt: Array[int] = [-1]
	_on_prompt(harness, plays_at_prompt)
	harness.act()
	harness.run()
	assert_int(plays_at_prompt[0]).is_greater_equal(0)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.LEARNER_INPUT)
	assert_int(harness.table.animations.size()).is_equal(plays_at_prompt[0])
	assert_int(harness.table.input_step_id).is_equal(harness.lines.current_step_id)
	harness.act()
	assert_int(harness.table.animations.size()).is_equal(plays_at_prompt[0] + 1)


func test_an_animation_report_sent_before_the_animation_is_asked_for_is_dropped() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.table.hooks["lock_input"] = func() -> void:
		harness.table.report_pass_animated(harness.table.highest_step_id())
	harness.act()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.PASS_ANIMATING)
	assert_int(harness.table.animations.size()).is_equal(0)
	harness.run()
	var plays: int = harness.table.animations.size()
	harness.table.hooks["lock_input"] = func() -> void:
		harness.table.report_play_animated(harness.table.highest_step_id())
	harness.act()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.ANIMATING)
	assert_int(harness.table.animations.size()).is_equal(plays + 1)
	assert_int(harness.table.animations[plays].seat).is_equal(LEARNER)


func test_a_collected_report_sent_while_the_trick_line_is_presented_is_dropped() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	var sent: Array[int] = [0]
	_on_line(
		harness,
		LessonLine.RESULT_TRICK_TAKEN,
		func() -> void:
			sent[0] += 1
			harness.table.report_trick_collected(harness.lines.current_step_id)
	)
	var guard: int = 0
	while harness.table.collected.is_empty() and guard < 20:
		guard += 1
		harness.act()
		harness.run_until(HandObservation.Phase.COLLECTING)
	assert_int(sent[0]).is_equal(1)
	assert_int(harness.phase()).is_equal(HandObservation.Phase.COLLECTING)
	assert_int(harness.table.collected.size()).is_equal(1)
	assert_int(harness.table.animations.size()).is_equal(4)
	assert_object(harness.lines.current).is_not_null()
	harness.table.finish_collect()
	assert_int(harness.phase()).is_not_equal(HandObservation.Phase.COLLECTING)


func test_an_advance_sent_while_the_scores_are_shown_is_dropped() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.table.hooks["show_scores"] = func() -> void:
		harness.lines.report_advanced(harness.table.highest_step_id())
	harness.play_to_score()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	assert_int(harness.results.size()).is_equal(0)
	harness.lines.advance()
	assert_int(harness.results.size()).is_equal(1)


func test_an_advance_sent_while_the_score_lines_highlights_are_raised_is_dropped() -> void:
	var harness: HandHarness = HandHarness.started(
		HandTestSupport.seeded(7, MatchLength.fixed_hands(2))
	)
	harness.table.hooks["show_scores"] = func() -> void:
		harness.table.hooks["raise_highlights"] = func() -> void:
			harness.lines.report_advanced(harness.table.highest_step_id())
	harness.play_to_score()
	assert_bool(harness.table.hooks.is_empty()).is_true()
	assert_int(harness.phase()).is_equal(HandObservation.Phase.HAND_RESULT_LINE)
	assert_int(harness.session.observe().hand_number).is_equal(1)
	assert_int(harness.table.count("show_table")).is_equal(1)


func test_answers_given_inside_their_own_request_are_still_accepted() -> void:
	var harness: HandHarness = HandHarness.started(HandTestSupport.seeded(7))
	harness.table.hooks["animate_pass"] = harness.table.finish_pass
	harness.act()
	assert_int(harness.table.animations.size()).is_greater(0)
	harness.run()
	harness.table.hooks["animate_play"] = harness.table.finish_animation
	var plays: int = harness.table.animations.size()
	harness.act()
	assert_int(harness.table.animations.size()).is_greater(plays + 1)
	harness.table.hooks["collect_trick"] = harness.table.finish_collect
	harness.run_until(HandObservation.Phase.LEARNER_INPUT)
	assert_int(harness.table.collected.size()).is_equal(1)
	harness.lines.hooks["present_line"] = func() -> void:
		if harness.lines.current.key == LessonLine.RESULT_MATCH_OVER:
			harness.lines.advance()
	harness.lines.answers_at_once = false
	harness.play_to_score()
	harness.lines.advance()
	assert_int(harness.results.size()).is_equal(1)


func test_lesson_session_drops_a_card_sent_while_its_prompt_is_presented() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	var sent: Array[int] = [0]
	harness.lines.hooks["present_line"] = func() -> void: _arm_lesson(harness, sent)
	harness.run()
	assert_int(sent[0]).is_equal(1)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])


func _arm_lesson(harness: LessonHarness, sent: Array[int]) -> void:
	if (
		harness.lines.current.speaker == Hearts.Speaker.TABLE
		and not harness.lines.current.awaits_advance
	):
		sent[0] += 1
		harness.table.report_card_chosen(harness.lines.current_step_id, &"5C")
	else:
		harness.lines.hooks["present_line"] = func() -> void: _arm_lesson(harness, sent)
