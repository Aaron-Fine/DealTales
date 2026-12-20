# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## Ports that answer at once, other learner positions and concealed views.


func test_ports_that_answer_inside_the_request_still_play_one_clean_lesson() -> void:
	var harness: LessonHarness = LessonHarness.new()
	harness.table.answers_at_once = true
	harness.lines.answers_at_once = true
	harness.start(LessonTestSupport.load_fixture())
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C"])
	assert_int(harness.results.size()).is_equal(0)
	harness.play("KC")
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.FINISHED)
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "KC", "QS"])
	assert_int(harness.results.size()).is_equal(1)
	assert_array(harness.results[0].score_deltas).contains_exactly([0, 0, 13, 0])
	assert_int(harness.results[0].cue_ids.size()).is_equal(1)
	(
		assert_array(harness.lines.keys())
		. contains_exactly(
			[
				"intro_objective",
				"reason_create_void",
				"remark_void_holds_queen",
				"reason_preserve_low",
				"prompt_follow_suit",
				"reason_discard_queen",
				"result_queen_taken",
			]
		)
	)


func test_restart_from_inside_the_finished_signal_starts_a_clean_run() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	# One shot, so the connection that captures the harness is gone after use.
	harness.session.finished.connect(
		func(_result: LessonResult) -> void: harness.session.restart(), CONNECT_ONE_SHOT
	)
	harness.play_through("5C")
	assert_int(harness.results.size()).is_equal(1)
	# The harness kept answering, so the new run is at the learner's turn.
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_int(harness.session.observe().cards_in_hands).is_equal(14)
	assert_array(harness.session.observe().scores).contains_exactly([0, 0, 0, 0])
	assert_array(harness.session.observe().cue_ids).is_empty()
	assert_object(harness.session.result()).is_null()
	harness.play_through("KC")
	assert_int(harness.results.size()).is_equal(2)
	assert_array(harness.results[1].score_deltas).contains_exactly([0, 0, 13, 0])


func test_a_void_learner_gets_the_void_prompt_and_may_play_anything() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5D", "KD", "4S", "8H"],
		["QS", "AD", "6D", "2H"]
	)
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	harness.run()
	assert_str(String(harness.lines.current.key)).is_equal("prompt_void")
	assert_array(LessonTestSupport.allowed_ids(harness.table.options)).contains_exactly(
		["5D", "KD", "4S", "8H"]
	)
	assert_str(HeartsRuleText.card_description(harness.table.options[3])).is_equal(
		"Eight of hearts. Can play. No clubs in hand."
	)
	harness.play("8H")
	harness.run()
	assert_array(harness.played_ids()).contains_exactly(["JC", "9C", "8H", "QS"])
	assert_array(harness.results[0].score_deltas).contains_exactly([14, 0, 0, 0])
	assert_int(harness.results[0].cues[0].penalty).is_equal(14)
	assert_str(harness.lines.find(&"result_queen_taken").rule_text).is_equal(
		(
			"The jack of clubs was the highest club. The eight of hearts adds 1 point. "
			+ "The queen of spades adds 13 points. The trick costs 14 points."
			+ " Points count against whoever takes them."
		)
	)


func test_a_leading_learner_gets_the_lead_prompt() -> void:
	var fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	fixture.leader = Hearts.Seat.LEARNER
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	assert_int(harness.phase()).is_equal(LessonObservation.Phase.LEARNER_INPUT)
	assert_str(String(harness.lines.current.key)).is_equal("prompt_lead")
	assert_array(LessonTestSupport.allowed_ids(harness.table.options)).contains_exactly(
		["5C", "KC", "4S", "8H"]
	)
	harness.play("4S")
	harness.run()
	assert_array(harness.played_ids()).contains_exactly(["4S", "QS", "4D", "3C"])
	assert_int(harness.results[0].trick.winner).is_equal(Hearts.Seat.JAMES)
	assert_str(String(harness.results[0].trick.winning_card.id)).is_equal("QS")
	assert_array(harness.results[0].score_deltas).contains_exactly([0, 0, 0, 13])
	assert_int(harness.lines.count(&"reason_forced_play")).is_equal(1)
	assert_int(harness.lines.count(&"remark_void_holds_queen")).is_equal(0)


func test_a_concealed_seat_view_carries_a_count_and_no_cards() -> void:
	var held: Array[PlayingCard] = LessonTestSupport.cards(["QS", "AD", "6D", "2H"])
	var hidden: TableSeatView = TableSeatView.new(Hearts.Seat.JAMES, false, held)
	assert_bool(hidden.face_up).is_false()
	assert_int(hidden.card_count).is_equal(4)
	assert_array(hidden.cards).is_empty()
	var shown: TableSeatView = TableSeatView.new(Hearts.Seat.JAMES, true, held)
	assert_array(LessonTestSupport.ids(shown.cards)).contains_exactly(["QS", "AD", "6D", "2H"])


func test_starting_again_with_another_fixture_replaces_the_run() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var old_step: int = harness.table.input_step_id
	assert_bool(harness.start(LessonTestSupport.fixture_with_james_club()).is_ok()).is_true()
	harness.table.report_card_chosen(old_step, &"KC")
	assert_int(harness.session.observe().cards_in_hands).is_equal(16)
	(
		assert_array(LessonTestSupport.ids(harness.session.observe().hand(Hearts.Seat.JAMES)))
		. contains_exactly(["QS", "AD", "2C", "2H"])
	)
	var result: LessonResult = harness.play_through("5C")
	assert_bool(result.queen_taken).is_false()
	assert_int(harness.results.size()).is_equal(1)


func test_a_failed_second_start_leaves_the_running_lesson_alone() -> void:
	var harness: LessonHarness = LessonHarness.at_first_turn()
	harness.run()
	var snapshot: String = harness.session.observe().state_fingerprint
	var calls: int = harness.table.calls.size()
	assert_bool(harness.start(null).is_ok()).is_false()
	assert_str(harness.session.observe().state_fingerprint).is_equal(snapshot)
	assert_int(harness.table.calls.size()).is_equal(calls)
	harness.play("KC")
	harness.run()
	assert_int(harness.results.size()).is_equal(1)


func test_a_learner_holding_only_clubs_is_told_to_follow_not_that_they_are_void() -> void:
	var fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5C", "KC", "2C", "7C"],
		["QS", "AD", "6D", "2H"]
	)
	var harness: LessonHarness = LessonHarness.at_first_turn(fixture)
	harness.run()
	assert_str(String(harness.lines.current.key)).is_equal("prompt_follow_suit")
	assert_bool(harness.lines.current.has_led_suit).is_true()
	assert_int(harness.lines.current.led_suit).is_equal(PlayingCard.Suit.CLUBS)
	assert_array(LessonTestSupport.allowed_ids(harness.table.options)).contains_exactly(
		["5C", "KC", "2C", "7C"]
	)
	for option: RuleResult in harness.table.options:
		assert_int(option.reason).is_equal(Hearts.RuleReason.FOLLOWS_SUIT)


func test_prompts_carry_the_led_suit_when_there_is_one() -> void:
	var void_fixture: HeartsFixture = LessonTestSupport.fixture_with_hands(
		["JC", "4D", "7D", "KH"],
		["3C", "9C", "8D", "5H"],
		["5D", "KD", "4S", "8H"],
		["QS", "AD", "6D", "2H"]
	)
	var void_learner: LessonHarness = LessonHarness.at_first_turn(void_fixture)
	void_learner.run()
	assert_str(String(void_learner.lines.current.key)).is_equal("prompt_void")
	assert_bool(void_learner.lines.current.has_led_suit).is_true()
	assert_int(void_learner.lines.current.led_suit).is_equal(PlayingCard.Suit.CLUBS)

	var lead_fixture: HeartsFixture = LessonTestSupport.copy_fixture()
	lead_fixture.leader = Hearts.Seat.LEARNER
	var leading: LessonHarness = LessonHarness.at_first_turn(lead_fixture)
	assert_str(String(leading.lines.current.key)).is_equal("prompt_lead")
	assert_bool(leading.lines.current.has_led_suit).is_false()
